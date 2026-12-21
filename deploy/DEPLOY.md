# FinOps — Guia de instalação

Um único guia para instalar o FinOps num servidor Windows: **Active Directory, banco, Key Vault, API + frontend (IIS)
e coletor**. Reserve de 2 a 3 horas na primeira vez.

> **Atualizando o FinOps atual** (em http, com segredos em arquivo)? Siga o **[UPDATE.md, seção 0](UPDATE.md)**. Ela
> usa as seções deste guia na ordem certa e diz o que guardar para o rollback.

O FinOps tem dois programas e um banco:

- **API + frontend** (`AzureFinOps.Api`): um site IIS em `https://finops.swmintl.com`. A API serve o Angular compilado
  (`wwwroot`), autentica os usuários com o Active Directory (Windows/Negotiate) e lê o banco. O forecast chama a Cost
  Management API da Azure.
- **Coletor** (`collect_azure_costs.py`, `vm_cost_allocation.py`, `azure_auth.py`): a Scheduled Task diária
  `AzureFinOps-Collect`. Ela lê os exports FOCUS do storage, o inventário (Resource Graph), os preços de varejo e as
  reservas, calcula o Custo por VM e grava no banco.
- **SQL Server**: o banco `FinOps`, schema `cost`, usado pelos dois.

**Nenhum segredo fica no servidor:**

```
pir-app-iis01 (Azure Arc, managed identity)
 ├─ Site IIS FinOps (https 443) ── app pool como gMSA SWMINTL\_svc_finops$
 │     forecast ──(Arc MI)──► Key Vault swm-kv-infra01 ──► FinOps--Azure--{TenantId,ClientId,ClientSecret}
 │              ──(app registration)──► management.azure.com
 │     dados   ──(Integrated Security)──► SQL pir-sql-db01.swmintl.com / FinOps
 └─ Task AzureFinOps-Collect ── roda como a mesma gMSA
       ──(Arc MI)──► Key Vault ──► os mesmos 3 segredos ──► Storage, Resource Graph, Reservations
       ──(Trusted_Connection)──► SQL
```

- **gMSA:** a senha é gerada e trocada pelo AD. Ninguém a conhece.
- **SQL:** Integrated Security, sem senha na connection string.
- **App registration** (Tenant ID, Client ID, Client Secret): só no Key Vault. O servidor conhece apenas a URL do vault
  e prova quem é com a **managed identity do Azure Arc**.
- Em produção, a API e o coletor **se recusam a rodar** se encontrarem segredo em arquivo. As mensagens estão na seção 12.
- O Key Vault **não** é necessário para o site subir: sem ele, os dashboards funcionam e só o forecast fica vazio.

---

## 0. Antes de começar

### Requisitos do servidor

| Item | Detalhe |
|---|---|
| SO | Windows Server 2019 ou superior, no domínio |
| IIS | Com Windows Authentication (seção 5) |
| .NET 8 Hosting Bundle | Runtime .NET 8 **e** módulo do IIS (seção 5) |
| Python | 3.10 ou superior, **instalado para todos os usuários**, com o launcher `py` (seção 5) |
| ODBC Driver 18 for SQL Server | Usado pelo coletor (seção 5) |
| Azure Arc | Servidor conectado ao Azure Arc com a managed identity do sistema. O `pir-app-iis01` já tem: o BackupOps usa |
| Rede de saída | HTTPS (443) para `login.microsoftonline.com`, `management.azure.com`, `prices.azure.com` e `saprodlogseastus.blob.core.windows.net`. O Key Vault é alcançado só pelo **private endpoint** (IP 10.x pela VPN) |
| Rede de entrada | 443 (e 80, só para redirecionar) dos usuários para o servidor |
| Certificado | Autoassinado para `finops.swmintl.com` (seção 6.4) |

A **máquina de build** (pode ser o seu PC) precisa de:
- repositório, .NET 8 SDK, Node.js 22 LTS e Azure CLI (`winget install Microsoft.AzureCLI`);
- para os testes do coletor, Python 3.10+ com `pip install -r Data\AzureFinOps.Collect-Modulo1\requirements-dev.txt`.

Os scripts de deploy usam **PowerShell remoting** (`Invoke-Command`) e o compartilhamento `\\pir-app-iis01\c$`.

### Informações a ter em mãos

| Item | Onde obter |
|---|---|
| Tenant ID, Client ID do app registration do FinOps | Azure Portal > App registrations. Vão para o Key Vault (3.2), não para o servidor |
| Client secret **Value** | Azure Portal > Certificates & secrets. O **Value**, não o *Secret ID*: ele só aparece na criação. Vai para o Key Vault (3.2) |
| Subscription do forecast | `AzureCostManagement__Scope` (seção 7) |
| IDs das subscriptions do inventário | Tabela da seção 8.2 |

### Ambiente alvo

| Item | Valor |
|---|---|
| Servidor (API, frontend e coletor) | `pir-app-iis01` |
| URL do site | `https://finops.swmintl.com` (o http na porta 80 só redireciona) |
| Site IIS, app pool e pasta | `FinOps`, `FinOps`, `C:\inetpub\FinOps` |
| Coletor (pasta e task) | `C:\Services\FinOpsCollector`, `AzureFinOps-Collect` |
| Domínio | `swmintl.com` (NetBIOS `SWMINTL`) |
| OU do grupo e da gMSA | `OU=FinOps,OU=Applications,OU=Global,OU=Groups,OU=_Tier2,DC=swmintl,DC=com` (ao lado da do BackupOps) |
| gMSA | `_svc_finops` (escrita `SWMINTL\_svc_finops$`) |
| SQL Server / banco | `pir-sql-db01.swmintl.com` / `FinOps` (schema `cost`) |
| Key Vault | `swm-kv-infra01` (o mesmo do BackupOps), segredos com prefixo `FinOps--` |
| Pasta de build | `C:\Deploy\FinOps` (`Api\` e `Collector\`) |

O site não usa grupos do AD: qualquer usuário autenticado do domínio acessa.

---

## 1. Active Directory

Crie na OU do FinOps (peça ao time de AD, ou rode como administrador do domínio):

| Item | Nome | Para quê |
|---|---|---|
| **gMSA** | `_svc_finops$` | Roda o app pool e a task do coletor, e acessa o SQL |
| Grupo de computadores | `FinOps-Servers` | Servidores que podem usar a gMSA (contém o `pir-app-iis01`) |

### 1.1 Criar a gMSA

Num controlador de domínio, ou numa máquina com o módulo AD (RSAT), como administrador do domínio:

```powershell
Import-Module ActiveDirectory
# OU do FinOps, ao lado da do BackupOps. Se não existir:
#   New-ADOrganizationalUnit -Name 'FinOps' -Path 'OU=Applications,OU=Global,OU=Groups,OU=_Tier2,DC=swmintl,DC=com'
$ou = 'OU=FinOps,OU=Applications,OU=Global,OU=Groups,OU=_Tier2,DC=swmintl,DC=com'

# 1. Chave KDS: uma vez por floresta. Já existe (o BackupOps usa gMSA), então este comando não faz nada.
if (-not (Get-KdsRootKey)) { Add-KdsRootKey -EffectiveImmediately }

# 2. Grupo com os servidores que podem usar a conta
New-ADGroup -Name 'FinOps-Servers' -GroupScope Global -GroupCategory Security -Path $ou -Description 'Servidores que podem usar a gMSA do FinOps'
Add-ADGroupMember -Identity 'FinOps-Servers' -Members (Get-ADComputer 'pir-app-iis01')

# 3. A gMSA. O SPN HTTP/finops.swmintl.com NÃO é criado aqui: ele entra na seção 6.6, junto com o app pool.
#    Antes disso, ele quebraria o login no site que já existe.
New-ADServiceAccount -Name '_svc_finops' -DNSHostName '_svc_finops.swmintl.com' -Path $ou `
  -PrincipalsAllowedToRetrieveManagedPassword 'FinOps-Servers' `
  -KerberosEncryptionType AES128, AES256
```

### 1.2 No servidor

O `pir-app-iis01` só enxerga o grupo novo depois de **reiniciar**. Combine a janela: o servidor também hospeda o
BackupOps. Depois do reboot, em PowerShell elevado:

```powershell
Install-WindowsFeature RSAT-AD-PowerShell
Install-ADServiceAccount -Identity '_svc_finops'
Test-ADServiceAccount    -Identity '_svc_finops'      # precisa imprimir True
```

Dê à gMSA o direito **Log on as a batch job**, exigido pela Scheduled Task:
1. Abra `secpol.msc` > *Local Policies* > *User Rights Assignment* > **Log on as a batch job** > *Add User or Group*.
2. Em *Object Types*, marque **Service Accounts**, e digite `SWMINTL\_svc_finops$`.

Se o direito vier de GPO (a caixa fica cinza), peça ao time de AD para incluir a conta na GPO. Para conferir:

```powershell
New-Item -ItemType Directory -Force C:\Temp | Out-Null
secedit /export /cfg C:\Temp\secpol.cfg /areas USER_RIGHTS | Out-Null
Select-String -Path C:\Temp\secpol.cfg -Pattern '^SeBatchLogonRight'      # deve conter o SID abaixo
(Get-ADServiceAccount _svc_finops).SID.Value
Remove-Item C:\Temp\secpol.cfg
```

### 1.3 Conta de serviço comum (só por exceção)

Use somente se uma gMSA não for possível. Registre a exceção e quem troca a senha: quando ela expira, o site e a
coleta param.

```powershell
New-ADUser -Name '_svc_finops' -SamAccountName '_svc_finops' -UserPrincipalName '_svc_finops@swmintl.com' `
  -Path $ou -Enabled $true -PasswordNeverExpires $true -CannotChangePassword $true -AccountPassword (Read-Host 'Senha' -AsSecureString)
```

Nas seções seguintes:
- troque `SWMINTL\_svc_finops$` por `SWMINTL\_svc_finops`;
- informe a senha quando pedida: no app pool e em `install-collector-task.ps1 -ServiceAccount 'SWMINTL\_svc_finops'`.

---

## 2. Banco de dados

Como administrador do SQL Server, da máquina de build.

### 2.1 Criar o banco e o schema (só num banco novo)

```powershell
cd Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;TrustServerCertificate=True;'
dotnet ef migrations script --idempotent --output C:\Deploy\FinOps\schema.sql

sqlcmd -S pir-sql-db01.swmintl.com -E -b -Q "CREATE DATABASE FinOps"
sqlcmd -S pir-sql-db01.swmintl.com -E -d FinOps -b -f 65001 -i C:\Deploy\FinOps\schema.sql
```

O script completo é **só para criar um banco novo**. Um banco existente é atualizado com as migrations pendentes
([UPDATE.md, seção 2](UPDATE.md)). Produção nunca aplica migrations sozinha. Para conferir:

```sql
SELECT MigrationId FROM FinOps.cost.__EFMigrationsHistory ORDER BY MigrationId;
```

### 2.2 Acesso da gMSA

A mesma conta serve à API e ao coletor:

```sql
USE master;
CREATE LOGIN [SWMINTL\_svc_finops$] FROM WINDOWS;          -- conta comum (exceção): [SWMINTL\_svc_finops]
USE FinOps;
CREATE USER [SWMINTL\_svc_finops$] FOR LOGIN [SWMINTL\_svc_finops$];

GRANT SELECT ON SCHEMA::cost TO [SWMINTL\_svc_finops$];                 -- API (views) + coletor
GRANT INSERT, UPDATE, DELETE ON cost.Focus_Staging      TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.IngestionLog       TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.AzureInventory     TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE         ON cost.AzureRetailPrice   TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.AzureCommitment    TO [SWMINTL\_svc_finops$];
GRANT EXECUTE ON cost.usp_MergeStagingToFact            TO [SWMINTL\_svc_finops$];  -- CostFact é escrita pela procedure
-- Custo por VM
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmBackupItem        TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO [SWMINTL\_svc_finops$];
```

- Sem `sa`, sem `db_owner` e sem senha SQL na aplicação.
- O SQL Server precisa resolver a conta no domínio (`Get-ADServiceAccount _svc_finops` funciona a partir dele).
- As migrations continuam sendo aplicadas por você ou pelo DBA, com a própria conta.
- Qualquer `permission denied` no log do coletor aponta um GRANT que falta.

### 2.3 Backup

Inclua o banco `FinOps` no backup normal do SQL Server. O histórico de custo pode ser recarregado dos exports enquanto
eles existirem no storage. Já os snapshots diários de inventário de VM (`cost.VmInventorySnapshot` e relacionadas)
**existem só no banco**.

---

## 3. Azure Key Vault (`swm-kv-infra01`)

O vault já existe e é o mesmo do BackupOps. O private endpoint, o DNS privado e a role **Key Vault Secrets User** da
managed identity do `pir-app-iis01` foram criados no [DEPLOY do BackupOps, §8.1–8.2](../../BackupOps/deploy/DEPLOY.md).
O acesso é controlado por RBAC.

Da máquina de build, com a Azure CLI e conectado à VPN (o vault não tem acesso público):

```powershell
az login
az account set --subscription 'Production'
$rg = 'RG-ENV-Production'; $vault = 'swm-kv-infra01'
$vaultId = az keyvault show --name $vault --resource-group $rg --query id -o tsv
```

### 3.1 Conferir o acesso

```powershell
# A identidade do pir-app-iis01 tem "Key Vault Secrets User", e você tem "Key Vault Secrets Officer"
$serverPrincipalId = az resource show --resource-group 'rg-azurearc' --resource-type 'Microsoft.HybridCompute/machines' `
  --name 'pir-app-iis01' --api-version 2024-07-10 --query identity.principalId -o tsv
az role assignment list --scope $vaultId --query "[].{role:roleDefinitionName, who:principalName, id:principalId}" -o table
```

Se faltar alguma role, siga o BackupOps §8.2. No **servidor**:

```powershell
Resolve-DnsName swm-kv-infra01.vault.azure.net                # termina num IP 10.x (private endpoint)
Test-NetConnection swm-kv-infra01.vault.azure.net -Port 443  # TcpTestSucceeded : True
[Environment]::GetEnvironmentVariable('IDENTITY_ENDPOINT', 'Machine')   # não pode estar vazio (Azure Arc)
```

### 3.2 Gravar os segredos

O nome é a chave de configuração com `--`. A API e o coletor leem **só** estes três nomes:

| Secret | Valor |
|---|---|
| `FinOps--Azure--TenantId` | Tenant ID |
| `FinOps--Azure--ClientId` | Application (client) ID do app registration do FinOps |
| `FinOps--Azure--ClientSecret` | **Value** do client secret (não o *Secret ID*) |

```powershell
az keyvault secret set --vault-name $vault --name 'FinOps--Azure--TenantId' --value '<tenant id>'
az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientId' --value '<client id>'

# O texto entre aspas no Read-Host é só o RÓTULO do prompt: nunca coloque o segredo nele. Rode a linha e cole o
# Value quando aparecer "Client secret VALUE:" (ele não aparece na tela). Use a mesma expiração do app registration.
$secret = [System.Net.NetworkCredential]::new('', (Read-Host 'Client secret VALUE' -AsSecureString)).Password
if (-not $secret) { throw 'Segredo vazio: nada foi digitado no prompt.' }
az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientSecret' --value $secret --expires '<AAAA-MM-DD>T00:00:00Z'
Remove-Variable secret

# Conferir sem mostrar o valor
az keyvault secret list --vault-name $vault --query "[?starts_with(name, 'FinOps--')].{name:name, enabled:attributes.enabled, expires:attributes.expires}" -o table
```

Se um valor de segredo apareceu na tela, foi colado num chat ou digitado na linha de comando, trate-o como exposto:
crie um secret novo no app registration, grave-o aqui e apague o antigo (3.4).

### 3.3 Auditoria

O diagnóstico `kv-audit` do vault (BackupOps §8.4) já registra todas as leituras. Para ver as do FinOps:
`AzureDiagnostics | where OperationName == "SecretGet" and id_s contains "FinOps--"`. Crie também um alerta de
expiração (`SecretNearExpiry`) para `FinOps--Azure--ClientSecret`.

### 3.4 Trocar ou bloquear

| Objetivo | Ação |
|---|---|
| **Trocar** o client secret | 1. Criar um secret novo no app registration. 2. Gravá-lo com `az keyvault secret set ... --name 'FinOps--Azure--ClientSecret'`. 3. Reciclar o app pool (`Restart-WebAppPool FinOps`); a task lê o vault a cada execução. 4. Conferir o forecast e a próxima coleta. 5. Apagar o secret antigo no app registration |
| **Trocar de app registration ou de tenant** | Atualizar os três segredos e reciclar o app pool. Nenhum arquivo do servidor muda |
| **Parar o acesso à Azure** | `az keyvault secret set-attributes --vault-name $vault --name 'FinOps--Azure--ClientSecret' --enabled false`, ou apagar o secret no app registration. Tokens já emitidos duram cerca de 1 hora. Os dashboards continuam; só o forecast e a coleta param |
| **Parar a coleta** | `Disable-ScheduledTask AzureFinOps-Collect` |

---

## 4. Build (na máquina de build)

Da raiz do repositório:

```powershell
git pull
.\deploy\scripts\build-release.ps1
```

O script:
- roda os testes (.NET e, se houver pytest, Python);
- compila o Angular;
- publica a API com o frontend em `wwwroot`;
- monta o pacote do coletor.

| Pasta | Conteúdo |
|---|---|
| `C:\Deploy\FinOps\Api` | API + `wwwroot`. **Sem `web.config` e sem `appsettings*.json`**: a configuração é a do servidor |
| `C:\Deploy\FinOps\Collector` | `collect_azure_costs.py`, `vm_cost_allocation.py`, `azure_auth.py`, `run_collect.ps1`, `requirements.txt`, `env.example` |

Cada pasta tem um `version.txt` com o commit e a data do build. `-SkipTests` pula os testes (não recomendado).

---

## 5. Servidor: IIS, .NET, Python e ODBC (no `pir-app-iis01`, PowerShell elevado)

Pule o que já estiver instalado: o `pir-app-iis01` já tem IIS e .NET 8 por causa do BackupOps.

```powershell
# 5.1 IIS com Windows Authentication
Install-WindowsFeature Web-Server, Web-Windows-Auth, Web-Mgmt-Console
```

**5.2 .NET 8 Hosting Bundle** (`dotnet-hosting-8.0.x-win.exe` de dotnet.microsoft.com), sempre **depois** do IIS:

```powershell
Start-Process C:\Temp\dotnet-hosting-win.exe -ArgumentList '/install /quiet /norestart' -Wait
dotnet --list-runtimes           # Microsoft.AspNetCore.App 8.x e Microsoft.NETCore.App 8.x
```

Só numa instalação nova do Hosting Bundle, rode `iisreset` fora do horário: ele reinicia **todos** os sites do servidor.

**5.3 Python 3.10+ para todos os usuários.** A task roda como a gMSA, que não enxerga um Python instalado no perfil de
outro usuário (`C:\Users\...\AppData`):

```powershell
# Instalador de python.org, por exemplo python-3.12.x-amd64.exe
Start-Process C:\Temp\python-3.12-amd64.exe -ArgumentList '/quiet InstallAllUsers=1 PrependPath=1 Include_launcher=1' -Wait
py -3 -c "import sys; print(sys.version, sys.executable)"        # o executável deve estar em C:\Program Files\...
```

**5.4 ODBC Driver 18 for SQL Server** (`msodbcsql.msi` da Microsoft):

```powershell
Start-Process msiexec -ArgumentList '/i C:\Temp\msodbcsql.msi /quiet IACCEPTMSODBCSQLLICENSETERMS=YES' -Wait
Get-OdbcDriver -Name 'ODBC Driver 18 for SQL Server' | Format-Table Name, Platform
```

---

## 6. Site IIS (no servidor, PowerShell elevado)

Antes, confirme que o servidor consegue usar a gMSA (precisa imprimir `True`):

```powershell
Test-ADServiceAccount -Identity '_svc_finops'
```

```powershell
Import-Module WebAdministration

# 6.1 App pool "No Managed Code" rodando como a gMSA (sem senha: o AD fornece)
New-WebAppPool -Name FinOps
Set-ItemProperty IIS:\AppPools\FinOps -Name managedRuntimeVersion -Value ''
Set-ItemProperty IIS:\AppPools\FinOps -Name processModel -Value @{
  identityType = 'SpecificUser'; userName = 'SWMINTL\_svc_finops$'; password = ''
}
# Conta comum (exceção): userName = 'SWMINTL\_svc_finops'; password = 'SENHA'

# 6.2 Site (API e frontend em C:\inetpub\FinOps). O http na porta 80 só redireciona para https (6.4).
#     Um conflito de binding cria o site PARADO: inicie e confira.
New-Item -ItemType Directory -Force C:\inetpub\FinOps | Out-Null
New-Website -Name FinOps -PhysicalPath C:\inetpub\FinOps -ApplicationPool FinOps -Port 80 -HostHeader finops.swmintl.com
Start-Website FinOps
Get-Website FinOps | Format-Table Name, State, PhysicalPath -AutoSize      # State = Started

# 6.3 Permissões: só administradores e a gMSA leem a pasta
icacls C:\inetpub\FinOps /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' 'NT AUTHORITY\SYSTEM:(OI)(CI)F' 'SWMINTL\_svc_finops$:(OI)(CI)RX'

#     O forecast lê o Key Vault: a gMSA precisa pedir token ao agente do Azure Arc
$arcGroup = 'Hybrid agent extension applications'
if (-not (Get-LocalGroupMember -Group $arcGroup | Where-Object Name -ieq 'SWMINTL\_svc_finops$')) {
  Add-LocalGroupMember -Group $arcGroup -Member 'SWMINTL\_svc_finops$'
}
```

### 6.4 HTTPS (certificado autoassinado)

Os usuários abrem `https://finops.swmintl.com` na porta 443. A API redireciona http para https e envia HSTS.

**6.4.1 Certificado.** Precisa ter `finops.swmintl.com` como DNS name (SAN). Tem validade de 2 anos: **anote a data**,
porque o site para de funcionar quando ele vence.

```powershell
$cert = New-SelfSignedCertificate -DnsName 'finops.swmintl.com' -CertStoreLocation Cert:\LocalMachine\My `
  -NotAfter (Get-Date).AddYears(2) -KeyExportPolicy NonExportable -FriendlyName 'FinOps (autoassinado)'
$cert | Format-Table Thumbprint, Subject, NotAfter -AutoSize
```

**6.4.2 Confiança nas estações (recomendado).** Sem isso, todo usuário vê um aviso de certificado e precisa aceitá-lo.
1. Exporte só a parte pública (`.cer`, **sem** a chave privada):

   ```powershell
   New-Item -ItemType Directory -Force C:\Temp | Out-Null
   Export-Certificate -Cert $cert -FilePath C:\Temp\finops.swmintl.com.cer -Type CERT
   ```

2. Peça ao time de AD para distribuí-la por GPO em *Computer Configuration > Policies > Windows Settings > Security
   Settings > Public Key Policies > Trusted Root Certification Authorities*.

O HSTS só passa a valer nas estações que confiam no certificado. Com um certificado não confiável, o navegador ignora o
cabeçalho e continua deixando o usuário aceitar o aviso.

**6.4.3 Binding https em 443 com SNI.** `-SslFlag 1` liga o Server Name Indication, que permite dividir a porta 443
com o BackupOps:

```powershell
Import-Module WebAdministration
$cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.DnsNameList.Unicode -contains 'finops.swmintl.com' } |
  Sort-Object NotAfter -Descending | Select-Object -First 1
if (-not $cert) { throw 'Nenhum certificado para finops.swmintl.com em Cert:\LocalMachine\My (6.4.1).' }

New-WebBinding -Name FinOps -Protocol https -Port 443 -HostHeader finops.swmintl.com -SslFlag 1
(Get-WebBinding -Name FinOps -Protocol https).AddSslCertificate($cert.Thumbprint, 'My')
Get-WebBinding -Name FinOps | Format-Table protocol, bindingInformation, sslFlags -AutoSize
```

Se `New-WebBinding` disser que o binding já existe, rode só a linha do `AddSslCertificate`. Para trocar o certificado
depois, rode `Remove-WebBinding -Name FinOps -Protocol https -Port 443 -HostHeader finops.swmintl.com` e repita este passo.

### 6.5 Autenticação do site (Windows ligado, Anonymous desligado)

Por PowerShell, **não** no `web.config` (lá causa HTTP 500.19):

```powershell
$site = 'FinOps'
$f = 'system.webServer/security/authentication'
$p = @{ PSPath = 'MACHINE/WEBROOT/APPHOST'; Location = $site }
Set-WebConfigurationProperty @p -Filter "$f/anonymousAuthentication" -Name enabled -Value $false
Set-WebConfigurationProperty @p -Filter "$f/windowsAuthentication"   -Name enabled -Value $true
# Obrigatório com a gMSA: o SPN fica na gMSA (6.6), então o IIS decifra o Kerberos com a identidade do pool.
# Sem isso, toda requisição recebe 401 (KRB_AP_ERR_MODIFIED).
Set-WebConfigurationProperty @p -Filter "$f/windowsAuthentication"   -Name useKernelMode -Value $true
Set-WebConfigurationProperty @p -Filter "$f/windowsAuthentication"   -Name useAppPoolCredentials -Value $true
```

Reinicie o **site**: reiniciar só o pool não recarrega a autenticação. Não use `iisreset`, porque o servidor tem outros
sites. Use `Restart-WebAppPool`, porque `Stop` seguido de `Start` falha com `0x80070425`:

```powershell
Stop-Website FinOps; Restart-WebAppPool FinOps; Start-Website FinOps
```

### 6.6 Kerberos (SPN na gMSA)

O nome do site precisa ser um **registro A**: com um CNAME, o navegador pede o SPN do nome canônico e o Kerberos falha.
O SPN precisa existir **uma vez**, na gMSA: um SPN duplicado também quebra o Kerberos.

```powershell
Resolve-DnsName finops.swmintl.com | Format-Table Name, Type, IPAddress     # Type = A
setspn -Q HTTP/finops.swmintl.com                                          # "No such SPN found", ou só _svc_finops$
setspn -S HTTP/finops.swmintl.com 'SWMINTL\_svc_finops$'                   # administrador do domínio; só se não listou
```

Numa estação do domínio, rode `klist purge`; depois `klist get HTTP/finops.swmintl.com` precisa retornar um ticket.
Testes no próprio servidor podem dar 401 por causa do loopback check: teste de uma estação.

---

## 7. Configuração da API (`web.config` do servidor)

Copie o template, que **não tem segredos**, e troque só o `REPLACE_WITH_SUBSCRIPTION_ID`:

```powershell
Copy-Item deploy\iis\web.config.template \\pir-app-iis01\c$\inetpub\FinOps\web.config      # da máquina de build
notepad \\pir-app-iis01\c$\inetpub\FinOps\web.config
```

| Variável | Valor |
|---|---|
| `ASPNETCORE_ENVIRONMENT` | `Production` |
| `ConnectionStrings__AzureFinOps` | `Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;Encrypt=True;TrustServerCertificate=True;` |
| `KeyVault__Uri` | `https://swm-kv-infra01.vault.azure.net/` |
| `AzureCostManagement__Scope` | `subscriptions/<id>` (ou `providers/Microsoft.Management/managementGroups/<id>`) |

**Não** coloque `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` nem senha na connection string: em
`Production` a API não inicia (500.30; mensagem na seção 12).

Esse `web.config` é a cópia do servidor: as atualizações nunca o sobrescrevem (`deploy-api.ps1` exclui `web.config` e
`appsettings*.json`). Ao salvar o arquivo, o app pool reinicia sozinho.

## 8. Coletor

### 8.1 Copiar os arquivos (da máquina de build)

```powershell
robocopy C:\Deploy\FinOps\Collector \\pir-app-iis01\c$\Services\FinOpsCollector /MIR /XF .env /XD .venv logs
Copy-Item deploy\scripts\install-collector-task.ps1 \\pir-app-iis01\c$\Services\
```

### 8.2 Criar o `.env` (no servidor)

```powershell
Copy-Item C:\Services\FinOpsCollector\env.example C:\Services\FinOpsCollector\.env
notepad C:\Services\FinOpsCollector\.env
```

O `env.example` já vem no modelo de produção: `FINOPS_KEYVAULT_URI`, `FINOPS_ENVIRONMENT=Production` e a connection
string com `Trusted_Connection=yes`. Preencha o storage e as subscriptions. **Nenhum segredo vai no `.env`.**

| Variável | Valor |
|---|---|
| `AZURE_STORAGE_ACCOUNT_URL`, `AZURE_EXPORT_CONTAINER`, `AZURE_EXPORT_DIRECTORY` | Storage dos exports FOCUS (`https://saprodlogseastus.blob.core.windows.net`, container e pasta dos exports) |
| `AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS` | IDs separados por vírgula (tabela abaixo) |
| `FINOPS_KEYVAULT_URI` | `https://swm-kv-infra01.vault.azure.net/` |
| `FINOPS_ENVIRONMENT` | `Production` |
| `SQL_CONNECTION_STRING` | `Driver={ODBC Driver 18 for SQL Server};Server=pir-sql-db01.swmintl.com;Database=FinOps;Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;` |

Subscriptions do inventário e do Custo por VM. `VM_COST_SUBSCRIPTIONS` usa os nomes e já tem padrão:

| Subscription | ID |
|---|---|
| Dev/Test | `4517ceb1-9564-429f-ab52-b97a0ec08aa4` |
| Disaster Recovery | `f4082018-d7e9-49b9-b644-dd419af5f9ad` |
| Infrastructure | `9d0311ea-4902-4cb2-a680-da223ec1f029` |
| Production | `b52dd522-8bbe-43cb-943d-5fa7ba813ff8` |
| SWMINTL Azure Subscription | `2c2eb57d-8da3-4a24-926a-027d2a66de42` |

Para conferir a lista: `az account list --query "[].{name:name, id:id}" -o table`. As variáveis `VM_COST_*` têm padrão
no `env.example` ([PRODUCAO_COLETA.md, seção 10](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md)).

### 8.3 Permissões do app registration na Azure

O app registration do FinOps (o mesmo de hoje) precisa de:

| Role | Escopo | Para quê |
|---|---|---|
| **Reader** | Cada subscription da tabela 8.2 | Resource Graph (inventário e Custo por VM) |
| **Cost Management Reader** | A subscription ou o management group do forecast | Forecast da API |
| **Storage Blob Data Reader** | Storage `saprodlogseastus` (ou o container dos exports) | Exports FOCUS |
| **Reservations Reader** | Tenant (`/providers/Microsoft.Capacity`) | Reservas e Savings Plans. Sem ela, o coletor pula as reservas e o resto funciona |

Num ambiente que já funciona, elas já existem. Para conferir:

```powershell
$appId = '<client id do app registration>'
az role assignment list --assignee $appId --all --query "[].{role:roleDefinitionName, scope:scope}" -o table
```

A managed identity do servidor **não** recebe nenhuma dessas roles: ela só lê o vault.

### 8.4 Ambiente Python, permissões e Scheduled Task (no servidor, PowerShell elevado)

```powershell
C:\Services\install-collector-task.ps1 -DailyAt '06:00'
```

O script:
- confere os arquivos e recusa um `.env` com segredo ou sem `FINOPS_KEYVAULT_URI`;
- confere a gMSA (`Test-ADServiceAccount`) e o Azure Arc (`IDENTITY_ENDPOINT`);
- cria a `.venv` (recusando um Python instalado por usuário) e instala as dependências;
- coloca a gMSA no grupo *Hybrid agent extension applications*;
- deixa a pasta legível só para administradores, SYSTEM e a gMSA, com escrita só em `logs`;
- registra a task `AzureFinOps-Collect` como `SWMINTL\_svc_finops$`:
  - sem senha e sem privilégios elevados;
  - diária, com limite de 2 h e 3 novas tentativas a cada 15 min.

Para reaproveitar os horários de outra task, use `-CopyTriggersFrom '<nome>'`. O script pode rodar de novo a qualquer
momento.

### 8.5 Primeira execução

```powershell
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
Get-ChildItem C:\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Wait
```

Espere, nesta ordem:
1. `Ambiente: Production`;
2. `Identidade Azure lida do Key Vault https://swm-kv-infra01.vault.azure.net/ (segredos ...): clientId=<id>`;
3. no fim, `Coleta finalizada com sucesso (sem erros).`

Numa base nova, a primeira carga lê todos os exports do storage e demora bem mais que as diárias.

---

## 9. Validação

De uma **estação do domínio** (no próprio servidor, o loopback check pode dar 401):

```powershell
# 9.1 Site, autenticação e redirecionamento (-k aceita o autoassinado só neste comando)
curl.exe -k -s -o NUL -w "%{http_code}`n" https://finops.swmintl.com/healthz                     # 401: pede credencial Windows
curl.exe -k -s -o NUL -w "%{http_code}`n" --negotiate -u : https://finops.swmintl.com/healthz    # 200
curl.exe -s -o NUL -w "%{http_code} %{redirect_url}`n" http://finops.swmintl.com/                # 307 https://finops.swmintl.com/
klist | Select-String 'HTTP/finops.swmintl.com'                                                  # ticket Kerberos

# 9.2 API
curl.exe -k -s --negotiate -u : https://finops.swmintl.com/api/v1/vm-costs/periods                # JSON
```

```powershell
# 9.3 Coletor (no servidor)
Get-ScheduledTask -TaskName 'AzureFinOps-Collect' | Get-ScheduledTaskInfo | Format-List LastRunTime, LastTaskResult, NextRunTime
#   LastTaskResult: 0 = sucesso; 2 = terminou com erros (ver o log); 4 = configuração de segurança inválida (seção 12)
```

```sql
-- 9.4 SQL: as sessões da API e do coletor usam a gMSA
SELECT login_name, program_name, COUNT(*) AS sessoes FROM sys.dm_exec_sessions
WHERE login_name LIKE '%_svc_finops%' GROUP BY login_name, program_name;

-- 9.5 Dados
SELECT TOP 5 BlobPath, Status, RowsLoaded, FinishedAtUtc FROM cost.IngestionLog ORDER BY IngestionId DESC;
SELECT BillingPeriod, COUNT(*) AS Linhas, SUM(BilledCost) AS Billed FROM cost.CostFact GROUP BY BillingPeriod ORDER BY 1 DESC;
SELECT BillingPeriod, Status, InventoryCoverage, StatusMessage FROM cost.VmCostPeriodSummary ORDER BY 1 DESC;
```

```powershell
# 9.6 Nenhum segredo em disco (no servidor; não pode retornar nada)
Select-String -Path C:\inetpub\FinOps\web.config, C:\Services\FinOpsCollector\.env -Pattern 'CLIENT_SECRET\s*=\s*\S|ClientSecret|Pwd=|Password='
```

Abra `https://finops.swmintl.com/` e confira Main (com o forecast), Category, AHB, Reservations e VM Cost.

---

## 10. Atualizações

Ver **[UPDATE.md](UPDATE.md)**. Sempre nesta ordem: **banco → coletor → API + frontend**. Resumo dos comandos em
[UPDATE_SUM.md](UPDATE_SUM.md).

## 11. Monitoramento

| Onde | O quê |
|---|---|
| Task Scheduler, `AzureFinOps-Collect` | `LastTaskResult` diferente de 0 |
| `C:\Services\FinOpsCollector\logs\collect-*.log` | Bloco `Erros na execucao` e a linha de resumo |
| `/healthz` | 200 enquanto a API responde. O IIS exige credencial: o monitor precisa de uma conta do domínio |
| Key Vault | Alerta `SecretNearExpiry` de `FinOps--Azure--ClientSecret` (3.3) |
| Certificado | Data de expiração do autoassinado (6.4.1) |

## 12. Solução de problemas

### Site e API

| Sintoma | Causa provável | Correção |
|---|---|---|
| **500.19** ao abrir o site | Bloco de autenticação no `web.config`, ou Hosting Bundle ausente | Usar o `deploy\iis\web.config.template` e refazer 6.5; `appcmd list modules` deve listar `AspNetCoreModuleV2` |
| **500.30** ao abrir o site | A API não iniciou | Event Viewer > Application (fonte `IIS AspNetCore Module V2`), ou ligar `stdoutLogEnabled="true"` no `web.config`, criar `C:\inetpub\FinOps\logs` com escrita para a gMSA e ler `logs\stdout*` |
| `AzureFinOps API refused to start: the Production security configuration is invalid.` | Guarda de segurança. As linhas seguintes dizem o que corrigir: `KeyVault:Uri is not configured`, `Environment variable AZURE_CLIENT_SECRET is set`, `ConnectionStrings:AzureFinOps contains a password`, `must use Integrated Security`, `REPLACE_WITH` | Ajustar o `web.config` conforme a seção 7 |
| `Login failed for user 'SWMINTL\_svc_finops$'` | Falta o login ou o usuário no SQL, ou o pool não roda como a gMSA | 2.2 e 6.1 |
| Forecast vazio; log `Could not read the FinOps app registration from Key Vault` | Vault inacessível, gMSA fora do grupo do Arc, ou role do servidor faltando | 3.1 e 6.3, depois `Restart-WebAppPool FinOps`. Os dashboards não são afetados |
| Log `... is incomplete: secret(s) ... are empty` | Segredo vazio ou com nome errado | 3.2 |
| Log `Entra ID rejected the FinOps app registration` | Secret expirado, revogado, ou *Secret ID* gravado em vez do **Value** | Gravar o Value certo (3.2). A API relê o vault sozinha |
| **404 / página padrão do IIS** | Hosting Bundle instalado antes do IIS | Reinstalar o Hosting Bundle e `iisreset` fora do horário |
| **401** repetido / pede senha | Endereço fora da zona *Local intranet* | Incluir `https://finops.swmintl.com` na zona *Local intranet* (GPO) ou na política `AuthServerAllowlist` do Edge/Chrome |
| **401** em toda requisição, evento Kerberos `KRB_AP_ERR_MODIFIED` | SPN na gMSA sem `useAppPoolCredentials`, SPN duplicado, ou o nome é CNAME | Refazer 6.5 e 6.6 e reiniciar o **site**; `klist purge` na estação |
| **401** só no próprio servidor | Loopback check | Testar de uma estação |
| Aviso de certificado no navegador | Autoassinado não confiável na estação | Distribuir o `.cer` por GPO (6.4.2), ou aceitar o aviso |
| Site `Stopped` logo depois de `New-Website` | Conflito de binding | `Get-WebBinding` e ajustar o host header ou a porta |
| `Start-WebAppPool ... 0x80070425` | O pool ainda estava parando | Usar `Restart-WebAppPool` |

### Coletor

| Sintoma | Causa provável | Correção |
|---|---|---|
| `LastTaskResult` **4**; log `Configuracao de producao invalida:` | Segredo no `.env`, senha na connection string ou `FINOPS_KEYVAULT_URI` ausente | Corrigir o `.env` conforme 8.2. A linha diz o que está errado |
| `LastTaskResult` 4; log `Falha ao ler o segredo ... ManagedIdentityCredential` ou `IDENTITY_ENDPOINT` | gMSA fora do grupo *Hybrid agent extension applications*, ou servidor sem Arc | Rodar de novo `install-collector-task.ps1` (8.4); `Get-Service himds` |
| `Falha ao ler o segredo ... Forbidden` | A identidade do servidor não tem *Key Vault Secrets User* (ou ainda está propagando) | 3.1 |
| `Falha ao ler o segredo ... ForbiddenByFirewall` | O DNS não resolve o private endpoint | 3.1 (`Resolve-DnsName` precisa dar 10.x) |
| `Segredo FinOps--Azure--... vazio ou inexistente` | Nome errado no vault | 3.2 |
| `LastTaskResult` 0x80070569, ou a task não inicia | gMSA sem *Log on as a batch job*, ou `Test-ADServiceAccount` falso | 1.2 |
| `Python da virtualenv nao encontrado` ou acesso negado ao Python | `.venv` ausente ou Python instalado por usuário | 5.3 e `install-collector-task.ps1` |
| `Login failed for user 'SWMINTL\_svc_finops$'` | Falta o login ou o usuário no SQL | 2.2 |
| `permission denied` em tabela `cost.*` | GRANT faltando | 2.2 |
| `invalid_client` / `AADSTS7000215` | *Secret ID* gravado em vez do **Value**, ou secret expirado | Gravar o **Value** certo (3.2) |
| `AuthorizationFailed` (Resource Graph / Reservations) | Falta Reader ou Reservations Reader ao app registration | 8.3 |
| `LastTaskResult` 2 | A coleta terminou com erros | Ler o bloco `Erros na execucao` no log |
