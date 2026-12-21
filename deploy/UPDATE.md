# FinOps — Guia de atualização

Como atualizar um ambiente já instalado ([DEPLOY.md](DEPLOY.md)): **banco** (migrations do EF Core), **coletor** e
**API + frontend**. Servidor: `pir-app-iis01`. SQL Server: `pir-sql-db01.swmintl.com`. Site: `https://finops.swmintl.com`.
Para ver só os comandos: [UPDATE_SUM.md](UPDATE_SUM.md).

**Esta release (versão 2: Custo por VM + segurança) se aplica de uma vez, pela [seção 0](#0-esta-release-versão-2-custo-por-vm--segurança).**
As seções 1 a 8 são para as atualizações seguintes.

---

## 0. Esta release: versão 2 (Custo por VM + segurança)

**De → para:**

| | Hoje (produção) | Versão 2 |
|---|---|---|
| Site | `http://finops.swmintl.com`, app pool `ApplicationPoolIdentity` | `https://finops.swmintl.com` (autoassinado), app pool como gMSA `SWMINTL\_svc_finops$`, Kerberos |
| Segredos | Client secret e senha SQL no `web.config` e no `.env` | Nenhum em disco: app registration no Key Vault `swm-kv-infra01` |
| SQL | Logins SQL com senha | gMSA com Integrated Security |
| Coletor | `C:\FinOps\AzureFinOps.Collect-Modulo1`, task `AzurreFinOps Collect` | `C:\Services\FinOpsCollector`, task `AzureFinOps-Collect` como gMSA |
| Funcionalidade | — | Dashboard **VM Cost**, snapshot diário de inventário de VM e alocação mensal |

**O que não muda:** os dashboards existentes e os números deles. A migration é só aditiva, e a recarga de ago–nov/2026
regrava as mesmas linhas. O passo B6 confere isso. O app registration continua o mesmo: o secret novo vem depois
(passo C4).

**Três fases:**
- **A. Preparação:** dias antes, sem impacto para os usuários.
- **B. Janela de deploy:** fora do horário. Cerca de 2 horas, mais o tempo da coleta.
- **C. Limpeza:** depois de uma semana estável.

Marque cada item ao concluir.

### Fase A: preparação (sem impacto)

**A1. Pré-checagens** (no `pir-app-iis01`, PowerShell elevado). Guarde a saída: ela é a referência do rollback.

```powershell
Resolve-DnsName finops.swmintl.com | Format-Table Name, Type, IPAddress, NameHost    # precisa ser Type = A (não CNAME)
setspn -Q HTTP/finops.swmintl.com                                                   # precisa dar "No such SPN found"
Get-Service himds | Format-Table Name, Status                                       # Running (Azure Arc)
[Environment]::GetEnvironmentVariable('IDENTITY_ENDPOINT', 'Machine')               # não vazio
Resolve-DnsName swm-kv-infra01.vault.azure.net                                      # IP 10.x

Import-Module WebAdministration
Get-Website FinOps | Format-Table Name, State, PhysicalPath, applicationPool -AutoSize
Get-WebBinding -Name FinOps | Format-Table protocol, bindingInformation, sslFlags -AutoSize
Get-ItemProperty "IIS:\AppPools\$((Get-Website FinOps).applicationPool)" -Name processModel | Format-List identityType, userName
(Get-ScheduledTask -TaskName 'AzurreFinOps Collect').Principal | Format-List UserId, LogonType
(Get-ScheduledTask -TaskName 'AzurreFinOps Collect').Triggers | Format-Table StartBoundary, Enabled
py -3 -c "import sys; print(sys.version, sys.executable)"
Get-OdbcDriver -Name 'ODBC Driver 18 for SQL Server' | Format-Table Name, Platform
```

Se o nome for CNAME, peça ao time de DNS um registro A antes de seguir. Se o SPN já existir em outra conta, resolva com
o time de AD antes de seguir.
- [ ] A1 ok

**A2. Active Directory:** [DEPLOY.md §1.1 e §1.2](DEPLOY.md#1-active-directory). Cria a gMSA (sem o SPN), exige um
**reboot** do servidor (combine a janela com o BackupOps) e o direito *Log on as a batch job*.
- [ ] `Test-ADServiceAccount _svc_finops` = True e direito de batch concedido

**A3. SQL:** login e GRANTs da gMSA, [DEPLOY.md §2.2](DEPLOY.md#22-acesso-da-gmsa). É aditivo: os logins SQL atuais
continuam funcionando até a fase C.
- [ ] A3 ok

**A4. Key Vault:** [DEPLOY.md §3.1 e §3.2](DEPLOY.md#3-azure-key-vault-swm-kv-infra01). Grave os três segredos
`FinOps--Azure--*` com o app registration **atual**:
- Tenant ID e Client ID: os mesmos de `AZURE_TENANT_ID` e `AZURE_CLIENT_ID` do `.env` atual
  (`C:\FinOps\AzureFinOps.Collect-Modulo1\.env`).
- Client secret: o `AZURE_CLIENT_SECRET` desse mesmo arquivo. Abra o arquivo no servidor e cole o valor no prompt do
  `Read-Host`. Não o copie para outro lugar.
- Expiração: a do secret atual (Azure Portal > App registrations > Certificates & secrets).

O secret novo entra no passo C4.
- [ ] Três segredos listados por `az keyvault secret list ... starts_with(name, 'FinOps--')`

**A5. Python e ODBC:** se A1 mostrou o Python em `C:\Users\...` ou sem o ODBC 18, siga
[DEPLOY.md §5.3 e §5.4](DEPLOY.md#5-servidor-iis-net-python-e-odbc-no-pir-app-iis01-powershell-elevado).
- [ ] Python em `C:\Program Files\...` e ODBC 18 instalado

**A6. Certificado:**
1. Crie o autoassinado e exporte o `.cer` ([DEPLOY.md §6.4.1 e §6.4.2](DEPLOY.md#64-https-certificado-autoassinado)).
2. Peça ao time de AD a GPO de *Trusted Root* com antecedência. Sem ela, os usuários veem um aviso e precisam aceitá-lo.
3. **Não** crie o binding ainda: ele é criado no passo B7.
- [ ] Certificado no `Cert:\LocalMachine\My` e GPO pedida

**A7. Build:** da máquina de build.

```powershell
cd D:\GitRepo\FinOps
git pull
.\deploy\scripts\build-release.ps1          # testes + C:\Deploy\FinOps\Api e \Collector
```
- [ ] Pacote gerado; anote o commit de `C:\Deploy\FinOps\Api\version.txt`

### Fase B: janela de deploy (fora do horário)

**B1. Cópias para o rollback** (no servidor, PowerShell elevado). Esta pasta tem os segredos atuais: só administradores
a leem, e ela é apagada na fase C.

```powershell
$rb = 'C:\Deploy\FinOps-rollback'
New-Item -ItemType Directory -Force $rb | Out-Null
icacls $rb /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' | Out-Null
Copy-Item C:\inetpub\FinOps\web.config "$rb\web.config"
Copy-Item C:\FinOps\AzureFinOps.Collect-Modulo1\.env "$rb\collector.env"
Get-ChildItem C:\inetpub\FinOps -Filter appsettings*.json | Copy-Item -Destination $rb
```

E o backup do banco, da máquina de build:

```powershell
sqlcmd -S pir-sql-db01.swmintl.com -E -b -Q "BACKUP DATABASE FinOps TO DISK = N'D:\Backups\FinOps-antes-v2-$(Get-Date -Format 'yyyyMMdd-HHmm').bak' WITH COPY_ONLY, COMPRESSION, CHECKSUM"
```
- [ ] B1 ok

**B2. Parar o coletor antigo** (no servidor). Ele não pode rodar depois da migration, porque recarregaria os meses sem
as colunas novas.

```powershell
Disable-ScheduledTask -TaskName 'AzurreFinOps Collect' | Out-Null
while (Get-CimInstance Win32_Process -Filter "Name = 'python.exe'" | Where-Object CommandLine -like '*AzureFinOps.Collect-Modulo1*') {
  'Coleta em andamento; aguardando...'; Start-Sleep 30 }
```
- [ ] Task antiga `Disabled` e nenhum python rodando

**B3. Banco:** migration `AddVmCostAllocation`, pela [seção 2](#2-banco-migrations-do-ef-core). O backup do passo 1
dela já foi feito em B1.
- [ ] `__EFMigrationsHistory` termina em `20261221112239_AddVmCostAllocation`

**B4. Preparar a recarga de ago–nov/2026** (no SQL, como DBA). As linhas desses meses foram carregadas sem
`ConsumedQuantity` e `SkuMeter`, que o Custo por VM precisa, e o MERGE não atualiza linhas existentes. Por isso, as
linhas dos blobs desses meses são apagadas e os blobs são liberados. A primeira coleta nova (B5) regrava tudo, e o B6
confere que os totais ficaram idênticos.

```sql
USE FinOps;
-- 1. Totais de antes (tabela temporária de trabalho; apagada no passo C5)
SELECT BillingPeriod, SubscriptionName, COUNT(*) AS Linhas,
       SUM(BilledCost) AS Billed, SUM(EffectiveCost) AS Effective
INTO dbo.Recarga_v2_Antes
FROM cost.CostFact
WHERE BillingPeriod IN ('202608', '202609', '202610', '202611')
GROUP BY BillingPeriod, SubscriptionName;

-- 2. Apagar as linhas e liberar os blobs (uma transação)
BEGIN TRAN;
SELECT DISTINCT SourceBlobPath INTO #blobs
FROM cost.CostFact WHERE BillingPeriod IN ('202608', '202609', '202610', '202611');

DELETE cf FROM cost.CostFact cf INNER JOIN #blobs b ON b.SourceBlobPath = cf.SourceBlobPath;

UPDATE il SET Status = 'ERROR', ErrorMessage = 'Recarga versao 2 (Custo por VM)', FinishedAtUtc = SYSUTCDATETIME()
FROM cost.IngestionLog il INNER JOIN #blobs b ON b.SourceBlobPath = il.BlobPath;
COMMIT;
```

A partir daqui, os dashboards de ago–nov ficam vazios até o fim do B5.
- [ ] B4 ok

**B5. Coletor novo** (seções 8.1 a 8.5 do DEPLOY):

1. Da máquina de build, copie os arquivos ([DEPLOY.md §8.1](DEPLOY.md#81-copiar-os-arquivos-da-máquina-de-build)).
2. No servidor, crie o `.env` a partir do `env.example` ([§8.2](DEPLOY.md#82-criar-o-env-no-servidor)). Copie do
   `.env` antigo **só** os valores não secretos (`AZURE_STORAGE_ACCOUNT_URL`, `AZURE_EXPORT_CONTAINER`,
   `AZURE_EXPORT_DIRECTORY`, `AZURE_RESOURCE_GRAPH_*` e, se mudaram, `RETAIL_*`/`COMMITMENTS_*`). **Não** copie
   `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` nem a `SQL_CONNECTION_STRING`.

   ```powershell
   Copy-Item C:\Services\FinOpsCollector\env.example C:\Services\FinOpsCollector\.env
   notepad C:\Services\FinOpsCollector\.env
   notepad C:\Deploy\FinOps-rollback\collector.env      # só para consultar os valores não secretos
   ```

3. Instale a task com os horários da antiga:

   ```powershell
   C:\Services\install-collector-task.ps1 -CopyTriggersFrom 'AzurreFinOps Collect'
   ```

4. Rode e acompanhe ([§8.5](DEPLOY.md#85-primeira-execução)). Esta execução recarrega os 4 meses e calcula o Custo por
   VM, por isso demora mais que as diárias:

   ```powershell
   Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
   Get-ChildItem C:\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Wait
   ```

   O log precisa ter:
   - `Ambiente: Production`;
   - `Identidade Azure lida do Key Vault ...: clientId=<id>`;
   - `Snapshot de VM ...: vms=N`;
   - `Custo por VM 2026xx publicado` para cada mês;
   - `Coleta finalizada com sucesso (sem erros).`

   Se a task bater o limite de 2 h, rode de novo: ela continua dos blobs que faltam.
- [ ] Log sem erros e `LastTaskResult` = 0

**B6. Conferir que os números não mudaram** (no SQL). O resultado tem que ser **vazio**:

```sql
SELECT a.BillingPeriod, a.SubscriptionName, a.Linhas, d.Linhas, a.Billed, d.Billed, a.Effective, d.Effective
FROM dbo.Recarga_v2_Antes a
FULL JOIN (
    SELECT BillingPeriod, SubscriptionName, COUNT(*) AS Linhas, SUM(BilledCost) AS Billed, SUM(EffectiveCost) AS Effective
    FROM cost.CostFact WHERE BillingPeriod IN ('202608', '202609', '202610', '202611')
    GROUP BY BillingPeriod, SubscriptionName
) d ON d.BillingPeriod = a.BillingPeriod AND d.SubscriptionName = a.SubscriptionName
WHERE a.Linhas IS NULL OR d.Linhas IS NULL OR a.Linhas <> d.Linhas OR a.Billed <> d.Billed OR a.Effective <> d.Effective;

SELECT BillingPeriod, Status, TotalBilled, Allocated, Unallocated, Difference, InventoryCoverage, StatusMessage
FROM cost.VmCostPeriodSummary ORDER BY BillingPeriod;
```

Esperado:
- a primeira consulta vazia;
- 202608 a 202611 com `Status = Published`, `Difference` entre -0,01 e 0,01 e `InventoryCoverage = LaterSnapshot`.

**Se a primeira consulta não vier vazia, pare** e não siga para o B7: veja o rollback (B10).
- [ ] B6 ok

**B7. API + frontend**, com o site parado (no servidor, PowerShell elevado). O site fica fora do ar por alguns minutos.

```powershell
Import-Module WebAdministration
$site = 'FinOps'; $pool = (Get-Website $site).applicationPool
Stop-Website $site

# 1. App pool como gMSA (DEPLOY 6.1)
Set-ItemProperty "IIS:\AppPools\$pool" -Name processModel -Value @{ identityType = 'SpecificUser'; userName = 'SWMINTL\_svc_finops$'; password = '' }

# 2. Permissões da pasta e grupo do Azure Arc (DEPLOY 6.3)
icacls C:\inetpub\FinOps /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' 'NT AUTHORITY\SYSTEM:(OI)(CI)F' 'SWMINTL\_svc_finops$:(OI)(CI)RX'
if (-not (Get-LocalGroupMember -Group 'Hybrid agent extension applications' | Where-Object Name -ieq 'SWMINTL\_svc_finops$')) {
  Add-LocalGroupMember -Group 'Hybrid agent extension applications' -Member 'SWMINTL\_svc_finops$' }

# 3. Autenticação com a identidade do pool (DEPLOY 6.5)
$p = @{ PSPath = 'MACHINE/WEBROOT/APPHOST'; Location = $site }
$f = 'system.webServer/security/authentication/windowsAuthentication'
Set-WebConfigurationProperty @p -Filter $f -Name useKernelMode -Value $true
Set-WebConfigurationProperty @p -Filter $f -Name useAppPoolCredentials -Value $true

# 4. Binding https 443 com SNI (DEPLOY 6.4.3)
$cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.DnsNameList.Unicode -contains 'finops.swmintl.com' } | Sort-Object NotAfter -Descending | Select-Object -First 1
New-WebBinding -Name $site -Protocol https -Port 443 -HostHeader finops.swmintl.com -SslFlag 1
(Get-WebBinding -Name $site -Protocol https).AddSslCertificate($cert.Thumbprint, 'My')

# 5. Remover appsettings*.json antigos, se houver (a cópia está em C:\Deploy\FinOps-rollback)
Get-ChildItem C:\inetpub\FinOps -Filter appsettings*.json | Remove-Item
```

Depois:

1. **SPN na gMSA** (administrador do domínio, [DEPLOY 6.6](DEPLOY.md#66-kerberos-spn-na-gmsa)):
   `setspn -S HTTP/finops.swmintl.com 'SWMINTL\_svc_finops$'`.
2. **`web.config` novo**, da máquina de build. Troque o `REPLACE_WITH_SUBSCRIPTION_ID` pelo valor de
   `AZURE_COSTMANAGEMENT_SCOPE` do `web.config` antigo ([DEPLOY 7](DEPLOY.md#7-configuração-da-api-webconfig-do-servidor)):

   ```powershell
   Copy-Item deploy\iis\web.config.template \\pir-app-iis01\c$\inetpub\FinOps\web.config -Force
   notepad \\pir-app-iis01\c$\inetpub\FinOps\web.config
   ```

3. **Código novo** ([seção 4](#4-api--frontend-completo)). O script guarda a versão anterior em
   `C:\inetpub\FinOps.old`, copia o pacote e inicia o pool e o site:

   ```powershell
   .\deploy\scripts\deploy-api.ps1
   ```
- [ ] Site `Started`, com bindings http 80 e https 443

**B8. Validação**, de uma estação do domínio: [DEPLOY.md §9](DEPLOY.md#9-validação) inteiro. Rode `klist purge` antes. Em
especial:
- [ ] `https://finops.swmintl.com/healthz` retorna 200 com `--negotiate`
- [ ] `http://` redireciona para `https://`
- [ ] Ticket Kerberos `HTTP/finops.swmintl.com` no `klist`
- [ ] Main com forecast; Category, AHB e Reservations com os mesmos números de antes
- [ ] VM Cost com 202608 a 202611 e o aviso "Inventário de referência: snapshot de ... (posterior ao mês)"
- [ ] `sys.dm_exec_sessions` com sessões da gMSA (API e coletor)
- [ ] Varredura de segredos (9.6) sem resultado

**B9. Comunicar** a URL nova `https://finops.swmintl.com` e, se a GPO do certificado ainda não estiver aplicada, que o
aviso de certificado é esperado. Anote o commit implantado.
- [ ] B9 ok

**B10. Rollback** (só se B5–B8 falharem). O banco fica como está: a migration é aditiva, e a versão antiga ignora as
colunas e tabelas novas.

```powershell
# API (no servidor)
Import-Module WebAdministration
$site = 'FinOps'; $pool = (Get-Website $site).applicationPool
Stop-Website $site
robocopy C:\inetpub\FinOps.old C:\inetpub\FinOps /MIR /XD logs | Out-Null                 # código anterior
Copy-Item C:\Deploy\FinOps-rollback\web.config C:\inetpub\FinOps\web.config -Force           # config anterior
Get-ChildItem C:\Deploy\FinOps-rollback -Filter appsettings*.json | Copy-Item -Destination C:\inetpub\FinOps
Set-ItemProperty "IIS:\AppPools\$pool" -Name processModel -Value @{ identityType = 'ApplicationPoolIdentity' }
Set-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $site -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name useAppPoolCredentials -Value $false
icacls C:\inetpub\FinOps /grant "IIS AppPool\${pool}:(OI)(CI)RX" | Out-Null
Remove-WebBinding -Name $site -Protocol https -Port 443 -HostHeader finops.swmintl.com
Restart-WebAppPool $pool; Start-Website $site
#   e, como administrador do domínio: setspn -D HTTP/finops.swmintl.com 'SWMINTL\_svc_finops$'

# Coletor (no servidor)
Disable-ScheduledTask -TaskName 'AzureFinOps-Collect' | Out-Null
Enable-ScheduledTask  -TaskName 'AzurreFinOps Collect' | Out-Null
Start-ScheduledTask   -TaskName 'AzurreFinOps Collect'
```

Se o rollback acontecer depois do B4, a task antiga recarrega os blobs liberados, porque eles estão com `Status = ERROR`.
Os dashboards de ago–nov voltam ao estado anterior. Confira com a consulta do B6.

### Fase C: limpeza (depois de uma semana estável)

**C1. Coletor antigo:** `Unregister-ScheduledTask -TaskName 'AzurreFinOps Collect' -Confirm:$false` e apagar
`C:\FinOps\AzureFinOps.Collect-Modulo1`. O `.env` dela tem segredos.

**C2. Cópias com segredos:**
- apagar `C:\Deploy\FinOps-rollback`;
- apagar a pasta `.old` anterior a esta release (`C:\inetpub\FinOps.old`), que tem o código antigo;
- apagar cópias locais de `publish-site\` e de `.env` antigos nas máquinas de build.

**C3. Logins SQL antigos** (DBA). Confira antes que ninguém mais os usa:

```sql
SELECT login_name, program_name, COUNT(*) FROM sys.dm_exec_sessions GROUP BY login_name, program_name;
-- Depois, para cada login antigo (os do .env e do web.config antigos):
-- USE FinOps; DROP USER [<login>];  USE master; DROP LOGIN [<login>];
```

**C4. Client secret novo.** Siga [DEPLOY.md §3.4, "Trocar"](DEPLOY.md#34-trocar-ou-bloquear): crie o secret, grave no
vault, recicle o app pool, confira o forecast e a próxima coleta. Depois **apague o secret antigo** no app
registration: ele esteve em arquivos.

**C5. Tabela de trabalho da recarga:** `DROP TABLE FinOps.dbo.Recarga_v2_Antes;`

- [ ] C1 a C5 concluídos

---

## 1. Antes de começar

### 1.1 Decidir o que atualizar

```powershell
git pull
git --no-pager log --oneline <commit-implantado>..HEAD --stat -- Backend Frontend Data deploy
```

`<commit-implantado>` é o que você anotou na última atualização (seção 7). Também está em `version.txt` no servidor:
`\\pir-app-iis01\c$\inetpub\FinOps\version.txt` e `\\pir-app-iis01\c$\Services\FinOpsCollector\version.txt`.

| O que mudou | Atualizar | Seção |
|---|---|---|
| `Data\AzureFinOps.Data-Modulo0\Migrations` (migration nova) | Banco | 2 |
| `Data\AzureFinOps.Collect-Modulo1\*.py`, `run_collect.ps1`, `requirements.txt` | Coletor | 3 |
| `Data\AzureFinOps.Collect-Modulo1\env.example` | Compare com o `.env` do servidor | 3.3 |
| `deploy\scripts\install-collector-task.ps1` | Rode de novo no servidor | 3.4 |
| `Backend\...` | API + frontend | 4 |
| `Data\AzureFinOps.Data-Modulo0\Entities` ou `Configurations` (sem migration) | API + frontend (a API usa o projeto Data) | 4 |
| Só `Frontend\...` | Só frontend | 5 |
| `deploy\iis\web.config.template` | Compare com o `web.config` do servidor | 4.2 |

Quando mais de uma se aplica, sempre nesta ordem: **banco → coletor → API/frontend**.

### 1.2 Avisar os usuários (opcional)

O site fica fora do ar por cerca de um minuto numa atualização completa da API (seção 4). A coleta não é afetada.

---

## 2. Banco (migrations do EF Core)

Faça **antes** de publicar a aplicação nova, da máquina de build. Requisitos:
- o EF tool, instalado uma vez: `dotnet tool install --global dotnet-ef --version 8.*`;
- **sua** conta Windows com **db_owner** ou **db_ddladmin** no `FinOps`. A gMSA só lê e escreve, de propósito.

```powershell
cd Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;TrustServerCertificate=True;'

# 1. Backup (a pasta precisa existir NO SQL Server; COPY_ONLY não interfere na cadeia de backup normal)
sqlcmd -S pir-sql-db01.swmintl.com -E -b -Q "BACKUP DATABASE FinOps TO DISK = N'D:\Backups\FinOps-antes-update-$(Get-Date -Format 'yyyyMMdd-HHmm').bak' WITH COPY_ONLY, COMPRESSION, CHECKSUM"

# 2. O que está pendente? As marcadas (Pending) serão aplicadas; nenhuma marcada = nada a fazer
dotnet ef migrations list

# 3. Conferir o que as pendentes fazem (nada impresso = só acrescentam)
Select-String Migrations\<migration-pendente>.cs -Pattern 'DropColumn|DropTable|AlterColumn|RenameColumn|RenameTable|DropIndex' | Where-Object { $_.Line -notmatch 'protected override void Down' }

# 4. Atualizar: aplica só as pendentes
dotnet ef database update
```

No passo 3, olhe só as linhas do método `Up()`: o `Down()` sempre tem `DropTable` e `DropColumn` para desfazer. Se o
`Up()` altera ou remove estrutura, faça o update logo antes do deploy das versões novas e não planeje rollback do banco.

Para conferir:

```sql
SELECT TOP 3 MigrationId, ProductVersion FROM FinOps.cost.__EFMigrationsHistory ORDER BY MigrationId DESC;
```

*Para um DBA, ou para revisar o SQL antes:* gere o script só das pendentes e aplique com `sqlcmd`:
1. `dotnet ef migrations script <última migration aplicada> --idempotent -o C:\Deploy\FinOps\update.sql` (a última
   aplicada é a primeira linha da consulta acima).
2. `sqlcmd -S pir-sql-db01.swmintl.com -E -d FinOps -b -f 65001 -i C:\Deploy\FinOps\update.sql`.

Tabela, view ou procedure nova que a gMSA precise escrever pede um GRANT novo
([DEPLOY.md §2.2](DEPLOY.md#22-acesso-da-gmsa)): a release diz quais.

> **Problema conhecido:** `20260902000000_RefreshResourceCategoryReservationAndVmRules.cs` não tem o atributo
> `[Migration]`, então o EF não a lista nem a aplica. Ela só recriava a view `cost.vw_ResourceCategoryCost`. Não
> afeta as atualizações; corrigir numa release própria, conferindo antes a definição da view em produção.

---

## 3. Coletor

O `.env` (configuração, sem segredos), a `.venv` e os `logs` ficam **no servidor** e não são tocados pela cópia.

### 3.1 Atualizar

```powershell
.\deploy\scripts\build-release.ps1              # se ainda não gerou o pacote
.\deploy\scripts\deploy-collector.ps1
```

O script:
1. desabilita a task `AzureFinOps-Collect` e espera a coleta em andamento terminar;
2. guarda a versão atual em `C:\Services\FinOpsCollector.old`;
3. copia o pacote (`/MIR`, preservando `.env`, `.venv` e `logs`);
4. roda `pip install -r requirements.txt` e habilita a task.

Se algo falhar, a task fica **desabilitada** e o script avisa.

<details><summary>Sem o script (comandos manuais)</summary>

```powershell
Invoke-Command -ComputerName pir-app-iis01 -ScriptBlock {
  Disable-ScheduledTask -TaskName 'AzureFinOps-Collect' | Out-Null
  while (Get-CimInstance Win32_Process -Filter "Name = 'python.exe'" | Where-Object CommandLine -like '*FinOpsCollector*') { Start-Sleep 30 }
  robocopy C:\Services\FinOpsCollector C:\Services\FinOpsCollector.old /MIR /XD .venv logs | Out-Null
}
robocopy C:\Deploy\FinOps\Collector \\pir-app-iis01\c$\Services\FinOpsCollector /MIR /XF .env /XD .venv logs
echo "robocopy exit code: $LASTEXITCODE"          # 0 a 7 = sucesso
Invoke-Command -ComputerName pir-app-iis01 -ScriptBlock {
  & C:\Services\FinOpsCollector\.venv\Scripts\python.exe -m pip install -q -r C:\Services\FinOpsCollector\requirements.txt
  Enable-ScheduledTask -TaskName 'AzureFinOps-Collect' | Out-Null
}
```
</details>

### 3.2 Conferir

```powershell
Invoke-Command -ComputerName pir-app-iis01 { Start-ScheduledTask -TaskName 'AzureFinOps-Collect' }   # opcional: rodar agora
Get-ChildItem \\pir-app-iis01\c$\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Tail 30
#   espere: "Coleta finalizada com sucesso (sem erros)."
```

Rode manualmente **pela task**, que usa a gMSA. Rodar `run_collect.ps1` com a sua conta usa as suas permissões no SQL,
não as da gMSA.

### 3.3 Quando o `env.example` mudou

Variáveis novas têm padrão no código, mas confira se a release pede um valor diferente:

```powershell
Compare-Object (Get-Content Data\AzureFinOps.Collect-Modulo1\env.example | Where-Object { $_ -match '^\w+=' } | ForEach-Object { ($_ -split '=')[0] }) `
               (Get-Content \\pir-app-iis01\c$\Services\FinOpsCollector\.env | Where-Object { $_ -match '^\w+=' } | ForEach-Object { ($_ -split '=')[0] })
```

`<=` indica uma variável que existe no exemplo e não no `.env` do servidor.

### 3.4 Quando o `install-collector-task.ps1` mudou

```powershell
Copy-Item deploy\scripts\install-collector-task.ps1 \\pir-app-iis01\c$\Services\ -Force
# no servidor, elevado: mantém os horários atuais
C:\Services\install-collector-task.ps1 -CopyTriggersFrom 'AzureFinOps-Collect'
```

---

## 4. API + frontend (completo)

O Angular vai no `wwwroot` da API, então o pacote da API já contém o frontend.

### 4.1 Atualizar

```powershell
.\deploy\scripts\build-release.ps1              # se ainda não gerou o pacote
.\deploy\scripts\deploy-api.ps1
```

O script:
1. confere que o site `FinOps` aponta para `C:\inetpub\FinOps`;
2. para **só** esse site e o app pool dele (nada de `iisreset`: o servidor tem outros sites);
3. guarda a versão atual em `C:\inetpub\FinOps.old`;
4. copia o pacote com `/MIR /XF web.config appsettings*.json /XD logs`;
5. inicia o pool e o site, mesmo se a cópia falhar.

<details><summary>Sem o script (comandos manuais)</summary>

```powershell
Invoke-Command -ComputerName pir-app-iis01 -ScriptBlock {
  Import-Module WebAdministration
  $pool = (Get-Website FinOps).applicationPool
  Stop-Website FinOps; Stop-WebAppPool $pool
  while ((Get-WebAppPoolState $pool).Value -ne 'Stopped') { Start-Sleep 1 }
  robocopy C:\inetpub\FinOps C:\inetpub\FinOps.old /MIR /XD logs | Out-Null
}
robocopy C:\Deploy\FinOps\Api \\pir-app-iis01\c$\inetpub\FinOps /MIR /XF web.config appsettings*.json /XD logs
echo "robocopy exit code: $LASTEXITCODE"          # 0 a 7 = sucesso
Invoke-Command -ComputerName pir-app-iis01 -ScriptBlock {
  Import-Module WebAdministration
  Start-WebAppPool (Get-Website FinOps).applicationPool; Start-Website FinOps
  Get-Website FinOps | Format-Table Name, State -AutoSize
}
```
</details>

### 4.2 Quando o `web.config.template` mudou

O `web.config` do servidor não é substituído. Compare e aplique a mudança à mão; o pool reinicia ao salvar:

```powershell
Compare-Object (Get-Content deploy\iis\web.config.template) (Get-Content \\pir-app-iis01\c$\inetpub\FinOps\web.config)
```

### 4.3 Conferir

De uma estação do domínio:

```powershell
curl.exe -k -s -o NUL -w "%{http_code}`n" --negotiate -u : https://finops.swmintl.com/healthz          # 200
curl.exe -k -s --negotiate -u : https://finops.swmintl.com/api/v1/vm-costs/periods                        # JSON
Get-Content \\pir-app-iis01\c$\inetpub\FinOps\version.txt                                                 # commit implantado
```

Abra o site com **Ctrl+F5**, porque o navegador pode manter o JavaScript anterior. Se o site der 500.30, veja
[DEPLOY.md §12](DEPLOY.md#12-solução-de-problemas): em produção, a API recusa configuração insegura.

---

## 5. Só frontend

Quando só `Frontend\` mudou, copie só o `wwwroot`. A API continua no ar:

```powershell
.\deploy\scripts\build-release.ps1 -SkipTests
.\deploy\scripts\deploy-api.ps1 -FrontendOnly
```

Peça aos usuários um **Ctrl+F5**. Se a tela antiga continuar aparecendo:
`Invoke-Command -ComputerName pir-app-iis01 { Import-Module WebAdministration; Restart-WebAppPool (Get-Website FinOps).applicationPool }`.

---

## 6. Rollback

| Parte | Ação |
|---|---|
| **Coletor** | No servidor: 1. `Disable-ScheduledTask AzureFinOps-Collect`. 2. `robocopy C:\Services\FinOpsCollector.old C:\Services\FinOpsCollector /MIR /XF .env /XD .venv logs`. 3. `.venv\Scripts\python.exe -m pip install -r requirements.txt`. 4. `Enable-ScheduledTask AzureFinOps-Collect` |
| **API + frontend** | Pare o site e o pool como em 4.1, rode `robocopy C:\inetpub\FinOps.old C:\inetpub\FinOps /MIR /XF web.config appsettings*.json /XD logs` e inicie os dois |
| **Só frontend** | `git checkout <commit-anterior>`, `build-release.ps1 -SkipTests`, `deploy-api.ps1 -FrontendOnly` |
| **Banco** | Normalmente **não** volte uma migration só aditiva: a aplicação anterior funciona no schema novo. Se a migration alterou ou removeu estrutura (conferência da seção 2), restaure o backup da seção 2 junto com as pastas `.old`. O restore perde o que foi coletado depois do backup. A coleta seguinte recarrega o mês corrente dos exports, mas os **snapshots de inventário de VM** desse intervalo se perdem |

O rollback da versão 2 inteira (segurança incluída) está no passo B10 da seção 0.

---

## 7. Depois de toda atualização

- [ ] `Get-ScheduledTask AzureFinOps-Collect` está *Ready*, e a última execução terminou com `LastTaskResult` 0.
- [ ] `https://finops.swmintl.com/` abre e os dashboards mostram dados atuais.
- [ ] Anote o commit implantado (`git rev-parse --short HEAD`), a data e a última migration. Esse é o
      `<commit-implantado>` da seção 1.1 na próxima vez.
- [ ] Apague as pastas `.old` depois de alguns dias sem problemas.

## 8. Publicando uma migration nova (para desenvolvedores)

- Gere com `dotnet ef migrations add <Nome>` em `Data\AzureFinOps.Data-Modulo0` e confira que o `Up()` só tem o
  esperado. Views e procedures entram com `migrationBuilder.Sql(SqlResource.Read(...))`, no padrão das existentes.
- Prefira migrations **só aditivas** (colunas anuláveis, tabelas novas): elas permitem atualizar o banco antes da
  aplicação e dispensam rollback do banco.
- Se a migration reaplica um `.sql` que mudou, guarde a versão anterior em `Sql\...\History\` para o `Down()`. Exemplo:
  `AddVmCostAllocation`.
- Tabela nova que o coletor escreve: inclua o GRANT na [DEPLOY.md §2.2](DEPLOY.md#22-acesso-da-gmsa) e na nota da release.
