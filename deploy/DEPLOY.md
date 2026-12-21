# FinOps — Guia de instalação

Instalação do zero num servidor Windows. Para atualizar o que já está instalado: [UPDATE_SUM.md](UPDATE_SUM.md).

O FinOps tem três partes:
- **API + frontend** (`AzureFinOps.Api`): site IIS em `https://finops.swmintl.com`. Serve o Angular (`wwwroot`),
  autentica com o Active Directory e lê o banco. O forecast chama a Cost Management API.
- **Coletor** (Python): a Scheduled Task diária `AzureFinOps-Collect`. Lê os exports FOCUS, o inventário, as reservas
  e os preços, calcula o Custo por VM e grava no banco.
- **Banco** `FinOps` (schema `cost`) no SQL Server.

**Nenhum segredo fica no servidor.** A API e o coletor rodam como a gMSA `SWMINTL\_svc_finops$` (senha gerida pelo
AD), acessam o SQL com Integrated Security e leem o app registration (Tenant ID, Client ID, Client Secret) do Key Vault
com a managed identity do Azure Arc. Em produção, os dois **se recusam a rodar** se encontrarem segredo em arquivo.
Diagrama: [FinOps Server.md](FinOps%20Server.md).

---

## 0. Antes de começar

| Item | Valor |
|---|---|
| Servidor | `pir-app-iis01` (já tem IIS, .NET 8 e Azure Arc por causa do BackupOps) |
| Site | `https://finops.swmintl.com` (443). O http fica na **8080** e só redireciona |
| IIS | Site, app pool e pasta `FinOps`, `FinOps`, `C:\inetpub\FinOps` |
| Coletor | `C:\Services\FinOpsCollector`, task `AzureFinOps-Collect` |
| gMSA | `_svc_finops` (`SWMINTL\_svc_finops$`) |
| OU | `OU=FinOps,OU=Applications,OU=Global,OU=Groups,OU=_Tier2,DC=swmintl,DC=com` |
| SQL | `pir-sql-db01.swmintl.com`, banco `FinOps` |
| Key Vault | `swm-kv-infra01` (o mesmo do BackupOps), segredos `FinOps--*` |
| Acesso ao site | Só os usuários listados no `web.config` do servidor (seção 7) |

**Servidor:** Windows Server 2019+, no domínio, conectado ao Azure Arc. Saída HTTPS para `login.microsoftonline.com`,
`management.azure.com`, `prices.azure.com` e `saprodlogseastus.blob.core.windows.net`; o Key Vault só pelo private
endpoint (IP 10.x). Entrada 443 e 8080 a partir das estações.

**Máquina de build:** repositório, .NET 8 SDK, Node.js 22 LTS, Azure CLI, PowerShell remoting para o servidor e acesso
a `\\pir-app-iis01\c$`. Rode tudo num PowerShell **fora do VS Code**: o terminal do VS Code quebra o `dotnet`
(erro `MSB4062`).

**Tenha em mãos:** Tenant ID, Client ID e o **Value** do client secret do app registration do FinOps (vão para o Key
Vault, seção 3), e o escopo do forecast (seção 7).

---

## 1. Active Directory

### 1.1 Criar a gMSA (administrador do domínio)

```powershell
Import-Module ActiveDirectory
$ou = 'OU=FinOps,OU=Applications,OU=Global,OU=Groups,OU=_Tier2,DC=swmintl,DC=com'
if (-not (Get-KdsRootKey)) { Add-KdsRootKey -EffectiveImmediately }        # já existe por causa do BackupOps

New-ADGroup -Name 'FinOps-Servers' -GroupScope Global -GroupCategory Security -Path $ou
Add-ADGroupMember -Identity 'FinOps-Servers' -Members (Get-ADComputer 'pir-app-iis01')

New-ADServiceAccount -Name '_svc_finops' -DNSHostName '_svc_finops.swmintl.com' -Path $ou `
  -PrincipalsAllowedToRetrieveManagedPassword 'FinOps-Servers' -KerberosEncryptionType AES128, AES256
```

O SPN **não** é criado aqui, só na seção 6.6.

### 1.2 No servidor

O servidor só enxerga o grupo novo depois de **reiniciar** (combine a janela: ele também hospeda o BackupOps). Depois,
em PowerShell elevado:

```powershell
Install-WindowsFeature RSAT-AD-PowerShell
Install-ADServiceAccount -Identity '_svc_finops'
Test-ADServiceAccount    -Identity '_svc_finops'      # True
```

Dê à gMSA o direito **Log on as a batch job** (exigido pela task): `secpol.msc` > *Local Policies* > *User Rights
Assignment* > **Log on as a batch job** > *Add User or Group* > *Object Types*: **Service Accounts** >
`SWMINTL\_svc_finops$`. Se a caixa estiver cinza, o direito vem de GPO: peça ao time de AD.

### 1.3 Conta comum (só por exceção)

Se uma gMSA não for possível, crie um usuário `_svc_finops` com senha que não expira. Nas seções seguintes use
`SWMINTL\_svc_finops` (sem `$`) e informe a senha no app pool e em `install-collector-task.ps1 -ServiceAccount`.
Registre quem troca a senha: quando ela expira, o site e a coleta param.

---

## 2. Banco de dados

### 2.1 Criar o banco (DBA, só num banco novo)

```powershell
cd D:\GitRepo\FinOps\Data\AzureFinOps.Data-Modulo0
dotnet ef migrations script --idempotent --output C:\Deploy\FinOps\schema.sql
sqlcmd -S pir-sql-db01.swmintl.com -E -b -Q "CREATE DATABASE FinOps"
sqlcmd -S pir-sql-db01.swmintl.com -E -d FinOps -b -f 65001 -i C:\Deploy\FinOps\schema.sql
```

Um banco existente é atualizado só com as migrations pendentes ([UPDATE.md](UPDATE.md), seção 3).

### 2.2 Acesso da gMSA

Depois do 2.1: as tabelas e a procedure precisam existir.

```sql
USE master;
CREATE LOGIN [SWMINTL\_svc_finops$] FROM WINDOWS;
USE FinOps;
CREATE USER [SWMINTL\_svc_finops$] FOR LOGIN [SWMINTL\_svc_finops$];

GRANT SELECT ON SCHEMA::cost TO [SWMINTL\_svc_finops$];
GRANT EXECUTE ON cost.usp_MergeStagingToFact            TO [SWMINTL\_svc_finops$];   -- a CostFact é escrita por ela
GRANT INSERT, UPDATE, DELETE ON cost.Focus_Staging      TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.IngestionLog       TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.AzureInventory     TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE         ON cost.AzureRetailPrice   TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.AzureCommitment    TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmBackupItem        TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO [SWMINTL\_svc_finops$];

-- Conferir
SELECT OBJECT_NAME(major_id) AS objeto, permission_name FROM sys.database_permissions
WHERE grantee_principal_id = USER_ID('SWMINTL\_svc_finops$') ORDER BY 1, 2;
```

A gMSA não altera estrutura: as migrations são aplicadas por um login com db_owner (UPDATE.md, seção 3).

### 2.3 Backup

Inclua o `FinOps` no backup normal do SQL Server. Os custos podem ser recarregados dos exports, mas os snapshots
diários de inventário de VM (`cost.VmInventorySnapshot` e relacionadas) **existem só no banco**.

---

## 3. Key Vault (`swm-kv-infra01`)

O vault, o private endpoint e a role **Key Vault Secrets User** da managed identity do `pir-app-iis01` já existem (feitos
no [DEPLOY do BackupOps, §8](../../BackupOps/deploy/DEPLOY.md)). Da máquina de build, na VPN:

```powershell
az login
az account set --subscription 'Production'
$vault = 'swm-kv-infra01'
```

### 3.1 Conferir o acesso (no servidor)

```powershell
Resolve-DnsName swm-kv-infra01.vault.azure.net                           # IP 10.x
Test-NetConnection swm-kv-infra01.vault.azure.net -Port 443             # True
[Environment]::GetEnvironmentVariable('IDENTITY_ENDPOINT', 'Machine')    # não vazio (Azure Arc)
```

### 3.2 Gravar os segredos

| Secret | Valor |
|---|---|
| `FinOps--Azure--TenantId` | Tenant ID |
| `FinOps--Azure--ClientId` | Client ID do app registration do FinOps |
| `FinOps--Azure--ClientSecret` | **Value** do client secret (não o *Secret ID*) |

```powershell
az keyvault secret set --vault-name $vault --name 'FinOps--Azure--TenantId' --value '<tenant id>'
az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientId' --value '<client id>'
# Cole o Value quando o prompt pedir (não aparece na tela). Use a expiração do secret no app registration.
$secret = [System.Net.NetworkCredential]::new('', (Read-Host 'Client secret VALUE' -AsSecureString)).Password
az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientSecret' --value $secret --expires '<AAAA-MM-DD>T00:00:00Z'
Remove-Variable secret
az keyvault secret list --vault-name $vault --query "[?starts_with(name, 'FinOps--')].{name:name, expires:attributes.expires}" -o table
```

Um secret que apareceu na tela, num chat ou num arquivo está exposto: troque-o (3.4). Crie um alerta
`SecretNearExpiry` para `FinOps--Azure--ClientSecret`.

### 3.4 Trocar ou bloquear

| Objetivo | Ação |
|---|---|
| **Trocar o client secret** | Criar o secret novo no app registration; gravá-lo com o `az keyvault secret set` de 3.2; `Restart-WebAppPool FinOps` no servidor (a task lê o vault a cada execução); conferir o forecast e a próxima coleta; **apagar o secret antigo** no app registration |
| Trocar de app registration | Atualizar os três segredos e reciclar o app pool |
| Parar o acesso à Azure | Apagar o secret no app registration. Os dashboards continuam; o forecast e a coleta param |
| Parar a coleta | `Disable-ScheduledTask AzureFinOps-Collect` |

---

## 4. Build (máquina de build)

```powershell
cd D:\GitRepo\FinOps
git pull
.\deploy\scripts\build-release.ps1          # -SkipTests pula os testes
```

Gera `C:\Deploy\FinOps\Api` (API + Angular em `wwwroot`, **sem** `web.config` e `appsettings`) e
`C:\Deploy\FinOps\Collector` (só os arquivos do coletor), cada um com um `version.txt` com o commit.

---

## 5. Servidor (no `pir-app-iis01`, PowerShell elevado)

Pule o que já estiver instalado.

```powershell
# 5.1 IIS com Windows Authentication e URL Authorization (a lista de usuários da seção 7)
Install-WindowsFeature Web-Server, Web-Windows-Auth, Web-Url-Auth, Web-Mgmt-Console

# 5.2 .NET 8 Hosting Bundle, sempre DEPOIS do IIS (numa instalação nova, iisreset fora do horário)
Start-Process C:\Temp\dotnet-hosting-win.exe -ArgumentList '/install /quiet /norestart' -Wait

# 5.3 Python 3.10+ para TODOS os usuários (a gMSA não enxerga um Python em C:\Users\...)
Start-Process C:\Temp\python-3.12-amd64.exe -ArgumentList '/quiet InstallAllUsers=1 PrependPath=1 Include_launcher=1' -Wait
py -3 -c "import sys; print(sys.executable)"                    # C:\Program Files\...

# 5.4 ODBC Driver 18 for SQL Server
Start-Process msiexec -ArgumentList '/i C:\Temp\msodbcsql.msi /quiet IACCEPTMSODBCSQLLICENSETERMS=YES' -Wait
```

---

## 6. Site IIS (no servidor, PowerShell elevado)

### 6.1 a 6.3 App pool, site e permissões

```powershell
Import-Module WebAdministration
Test-ADServiceAccount -Identity '_svc_finops'                   # True

# 6.1 App pool "No Managed Code" como a gMSA (sem senha)
New-WebAppPool -Name FinOps
Set-ItemProperty IIS:\AppPools\FinOps -Name managedRuntimeVersion -Value ''
Set-ItemProperty IIS:\AppPools\FinOps -Name processModel -Value @{ identityType = 'SpecificUser'; userName = 'SWMINTL\_svc_finops$'; password = '' }

# 6.2 Site: o http na 8080 só redireciona para o https (6.4)
New-Item -ItemType Directory -Force C:\inetpub\FinOps | Out-Null
New-Website -Name FinOps -PhysicalPath C:\inetpub\FinOps -ApplicationPool FinOps -Port 8080 -HostHeader finops.swmintl.com
Start-Website FinOps

# 6.3 Pasta só para administradores e a gMSA; a gMSA pede token ao Azure Arc (Key Vault)
icacls C:\inetpub\FinOps /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' 'NT AUTHORITY\SYSTEM:(OI)(CI)F' 'SWMINTL\_svc_finops$:(OI)(CI)RX'
Add-LocalGroupMember -Group 'Hybrid agent extension applications' -Member 'SWMINTL\_svc_finops$'
```

### 6.4 HTTPS (certificado autoassinado)

```powershell
# 6.4.1 Certificado de 2 anos: ANOTE a data de expiração
$cert = New-SelfSignedCertificate -DnsName 'finops.swmintl.com' -CertStoreLocation Cert:\LocalMachine\My `
  -NotAfter (Get-Date).AddYears(2) -KeyExportPolicy NonExportable -FriendlyName 'FinOps (autoassinado)'

# 6.4.2 Parte pública para a GPO de Trusted Root (sem ela, o usuário vê um aviso de certificado)
Export-Certificate -Cert $cert -FilePath C:\Temp\finops.swmintl.com.cer -Type CERT

# 6.4.3 Binding 443 com SNI (divide a porta com o BackupOps)
New-WebBinding -Name FinOps -Protocol https -Port 443 -HostHeader finops.swmintl.com -SslFlag 1
(Get-WebBinding -Name FinOps -Protocol https).AddSslCertificate($cert.Thumbprint, 'My')
Get-WebBinding -Name FinOps | Format-Table protocol, bindingInformation
```

Peça ao time de AD para distribuir o `.cer` por GPO (*Computer Configuration > ... > Public Key Policies > Trusted Root
Certification Authorities*). Para trocar o certificado: `Remove-WebBinding` do https e repita 6.4.

### 6.5 Autenticação (por PowerShell, **não** no `web.config`: lá dá 500.19)

```powershell
$p = @{ PSPath = 'MACHINE/WEBROOT/APPHOST'; Location = 'FinOps' }
$f = 'system.webServer/security/authentication'
Set-WebConfigurationProperty @p -Filter "$f/anonymousAuthentication" -Name enabled -Value $false
Set-WebConfigurationProperty @p -Filter "$f/windowsAuthentication"   -Name enabled -Value $true
Set-WebConfigurationProperty @p -Filter "$f/windowsAuthentication"   -Name useKernelMode -Value $true
Set-WebConfigurationProperty @p -Filter "$f/windowsAuthentication"   -Name useAppPoolCredentials -Value $true   # SPN na gMSA
Stop-Website FinOps; Restart-WebAppPool FinOps; Start-Website FinOps
```

Nunca use `iisreset`: o servidor tem outros sites.

### 6.6 Kerberos (SPN na gMSA)

```powershell
Resolve-DnsName finops.swmintl.com | Format-Table Name, Type     # precisa ser A, não CNAME
setspn -Q HTTP/finops.swmintl.com                              # "No such SPN found" ou só _svc_finops$
setspn -S HTTP/finops.swmintl.com 'SWMINTL\_svc_finops$'       # administrador do domínio
```

Se o SPN já existir em **outra** conta, remova-o de lá antes (`setspn -D`): SPN duplicado quebra o Kerberos.

---

## 7. `web.config` do servidor

Copie o template (da máquina de build) e edite:

```powershell
Copy-Item deploy\iis\web.config.template \\pir-app-iis01\c$\inetpub\FinOps\web.config
notepad \\pir-app-iis01\c$\inetpub\FinOps\web.config
```

| O que editar | Valor |
|---|---|
| `AzureCostManagement__Scope` | `subscriptions/<id>` ou `providers/Microsoft.Management/managementGroups/<id>` |
| `<authorization>` | Uma linha `<add accessType="Allow" users="SWMINTL\<usuario>" />` por usuário com acesso, ou `roles="SWMINTL\<grupo>"` para um grupo do AD. **Sem essa lista, qualquer usuário do domínio entra**: a API só exige login |

O resto já vem certo (`Production`, connection string com Integrated Security, `KeyVault__Uri`). **Não** coloque
`AZURE_CLIENT_SECRET` nem senha: a API não inicia (500.30).

Esse arquivo fica só no servidor e nenhuma atualização o sobrescreve. Ao salvar, o app pool reinicia sozinho.

---

## 8. Coletor

### 8.1 Copiar (da máquina de build)

```powershell
robocopy C:\Deploy\FinOps\Collector \\pir-app-iis01\c$\Services\FinOpsCollector /MIR /XF .env /XD .venv logs
Copy-Item deploy\scripts\install-collector-task.ps1 \\pir-app-iis01\c$\Services\
```

### 8.2 `.env` (no servidor, sem segredos)

```powershell
Copy-Item C:\Services\FinOpsCollector\env.example C:\Services\FinOpsCollector\.env
notepad C:\Services\FinOpsCollector\.env
```

O `env.example` já vem com `FINOPS_KEYVAULT_URI`, `FINOPS_ENVIRONMENT=Production` e a connection string com
`Trusted_Connection=yes`. Preencha:

| Variável | Valor |
|---|---|
| `AZURE_STORAGE_ACCOUNT_URL`, `AZURE_EXPORT_CONTAINER`, `AZURE_EXPORT_DIRECTORY` | Storage dos exports FOCUS (`https://saprodlogseastus.blob.core.windows.net`) |
| `AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS` | IDs abaixo, separados por vírgula |

| Subscription | ID |
|---|---|
| Dev/Test | `4517ceb1-9564-429f-ab52-b97a0ec08aa4` |
| Disaster Recovery | `f4082018-d7e9-49b9-b644-dd419af5f9ad` |
| Infrastructure | `9d0311ea-4902-4cb2-a680-da223ec1f029` |
| Production | `b52dd522-8bbe-43cb-943d-5fa7ba813ff8` |
| SWMINTL Azure Subscription | `2c2eb57d-8da3-4a24-926a-027d2a66de42` |

### 8.3 Roles do app registration na Azure

| Role | Escopo | Para quê |
|---|---|---|
| Reader | Cada subscription acima | Inventário e Custo por VM |
| Cost Management Reader | Escopo do forecast | Forecast |
| Storage Blob Data Reader | Storage `saprodlogseastus` | Exports FOCUS |
| Reservations Reader | `/providers/Microsoft.Capacity` | Reservas (sem ela, o resto funciona) |

Conferir: `az role assignment list --assignee <client id> --all --query "[].{role:roleDefinitionName, scope:scope}" -o table`.

### 8.4 `.venv` e Scheduled Task (no servidor, elevado)

```powershell
C:\Services\install-collector-task.ps1 -DailyAt '06:00'
```

O script confere o `.env` (recusa segredo), a gMSA e o Azure Arc, cria a `.venv`, ajusta as permissões da pasta e
registra a task como a gMSA (diária, limite de 2 h, 3 novas tentativas). Pode rodar de novo a qualquer momento.

### 8.5 Primeira execução

```powershell
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
Get-ChildItem C:\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Wait
```

Espere `Ambiente: Production`, `Identidade Azure lida do Key Vault ...` e, no fim, `Coleta finalizada com sucesso`.
A primeira carga lê todos os exports e demora mais que as diárias.

---

## 9. Validação

De uma **estação do domínio** (no próprio servidor, o loopback check dá 401):

```powershell
klist purge
curl.exe -k -s -o NUL -w "%{http_code}`n" --negotiate -u : https://finops.swmintl.com/healthz    # 200
curl.exe -s -o NUL -w "%{http_code} %{redirect_url}`n" http://finops.swmintl.com:8080/           # 307 https://finops.swmintl.com/
klist | Select-String 'HTTP/finops.swmintl.com'                                                  # ticket Kerberos
```

No servidor:

```powershell
Get-ScheduledTask AzureFinOps-Collect | Get-ScheduledTaskInfo | Format-List LastRunTime, LastTaskResult   # 0
# Nenhum segredo em disco: não pode retornar nada
Select-String -Path C:\inetpub\FinOps\web.config, C:\Services\FinOpsCollector\.env `
  -Pattern 'name="AZURE_CLIENT_SECRET"|^\s*AZURE_CLIENT_SECRET\s*=\s*\S|Password=|Pwd=' | Where-Object { $_.Line -notmatch '^\s*#' }
```

No SQL, as sessões da API e do coletor usam a gMSA:

```sql
SELECT login_name, COUNT(*) AS sessoes FROM sys.dm_exec_sessions WHERE login_name LIKE '%_svc_finops%' GROUP BY login_name;
```

Abra `https://finops.swmintl.com` e confira Main (com o forecast), Category, AHB, Reservations e VM Cost.

---

## 10. Atualizações

[UPDATE_SUM.md](UPDATE_SUM.md) (comandos) e [UPDATE.md](UPDATE.md) (detalhes). Ordem: banco → coletor → API.

## 11. Monitoramento

| Onde | O quê |
|---|---|
| Task `AzureFinOps-Collect` | `LastTaskResult` diferente de 0 |
| `C:\Services\FinOpsCollector\logs\collect-*.log` | Bloco `Erros na execucao` |
| Key Vault | Alerta `SecretNearExpiry` do client secret |
| Certificado do site | Expira 2 anos depois da criação |

## 12. Solução de problemas

### Site e API

| Sintoma | Causa | Correção |
|---|---|---|
| **500.19** | Bloco de autenticação no `web.config`, Hosting Bundle ausente ou URL Authorization não instalada | Usar o template (seção 7), refazer 6.5, conferir 5.1 e 5.2 |
| **500.30** | A API não iniciou | Event Viewer > Application, fonte `IIS AspNetCore Module V2` |
| `AzureFinOps API refused to start: the Production security configuration is invalid.` | `AZURE_CLIENT_SECRET` no `web.config`, senha ou `REPLACE_WITH` na connection string, ou `KeyVault__Uri` vazio | A mensagem diz qual; corrigir conforme a seção 7 |
| `Login failed for user 'SWMINTL\_svc_finops$'` | Falta login no SQL, ou o pool não roda como a gMSA | 2.2 e 6.1 |
| Forecast vazio; log `Could not read the FinOps app registration from Key Vault` | Vault inacessível ou gMSA fora do grupo do Arc | 3.1 e 6.3, depois `Restart-WebAppPool FinOps` |
| Log `Entra ID rejected the FinOps app registration` | Secret expirado ou *Secret ID* gravado em vez do **Value** | 3.2 |
| **401** em toda requisição (`KRB_AP_ERR_MODIFIED`) | SPN ausente ou duplicado, nome é CNAME, ou falta `useAppPoolCredentials` | 6.5 e 6.6; `klist purge` na estação |
| **401** só para alguns usuários | Usuário fora da lista `<authorization>` | Incluir na lista (seção 7) |
| **401** / pede senha no navegador | Site fora da zona *Local intranet* | Incluir `https://finops.swmintl.com` na zona por GPO |
| Aviso de certificado | Estação não confia no autoassinado | GPO do `.cer` (6.4.2) |
| `0x80070425` ao iniciar o pool | O pool ainda estava parando | `Restart-WebAppPool` |

### Coletor

| Sintoma | Causa | Correção |
|---|---|---|
| `LastTaskResult` 4; `Configuracao de producao invalida:` | Segredo ou senha no `.env`, ou `FINOPS_KEYVAULT_URI` vazio | 8.2 (a linha diz o quê) |
| `Falha ao ler o segredo ... ManagedIdentityCredential` | gMSA fora do grupo do Arc, ou servidor sem Arc | Rodar de novo 8.4; `Get-Service himds` |
| `Falha ao ler o segredo ... Forbidden` / `ForbiddenByFirewall` | Falta *Key Vault Secrets User*, ou DNS sem o private endpoint | 3.1 |
| `LastTaskResult` 0x80070569 | gMSA sem *Log on as a batch job* | 1.2 |
| `EXECUTE permission was denied on the object 'usp_...'` | Falta `GRANT EXECUTE` | 2.2 e rodar a task de novo |
| `permission denied` em tabela `cost.*` | GRANT faltando | 2.2 |
| `invalid_client` / `AADSTS7000215` | *Secret ID* em vez do **Value**, ou secret expirado | 3.2 |
| `AuthorizationFailed` | Falta uma role do app registration | 8.3 |
| `HTTP Error 429` (retail pricing) | Limite da API de preços | Nada: a próxima execução tenta de novo |
| `LastTaskResult` 2 | A coleta terminou com erros | Bloco `Erros na execucao` no log |
