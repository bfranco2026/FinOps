# FinOps — Guia de instalação

Um único guia para instalar o FinOps num servidor Windows: **banco de dados, API + frontend (IIS) e coletor (Python)**.
Reserve de 1 a 2 horas na primeira vez. Para atualizar um ambiente que já está instalado, use o **[UPDATE.md](UPDATE.md)**.

O FinOps tem dois programas e um banco:

- **API + frontend** (`AzureFinOps.Api`): um site IIS. A API serve o Angular compilado (`wwwroot`), autentica os usuários
  com o Active Directory (Windows/Negotiate) e lê o banco. O forecast chama a Cost Management API da Azure.
- **Coletor** (`collect_azure_costs.py` + `vm_cost_allocation.py`): uma Scheduled Task diária que lê os exports FOCUS do
  storage, o inventário (Resource Graph), os preços de varejo e as reservas, calcula o Custo por VM e grava no banco.
- **SQL Server**: o banco `FinOps`, schema `cost`, usado pelos dois.

> **Modelo de segurança documentado aqui: o atual.** O app registration (Tenant ID, Client ID e Client Secret) fica em
> texto puro no `web.config` da API e no `.env` do coletor, e o acesso ao SQL usa logins SQL com senha. O
> [Plano_Modernizacao_Seguranca.md](../Docs/Plano_Modernizacao_Seguranca.md) troca isso por gMSA, Key Vault e HTTPS.
> Os passos que mudam com ele estão marcados com **🔒 Plano de segurança**.

---

## 0. Antes de começar

### Ambiente

| Item | Valor |
|---|---|
| Servidor (API, frontend e coletor) | `pir-app-iis01` |
| URL do site | `http://finops.swmintl.com` (só http hoje; 🔒 Plano de segurança, Fase 6: `https://`) |
| Site IIS / pasta | `FinOps` / `C:\inetpub\FinOps` (o nome do app pool é lido do site pelos scripts) |
| Coletor (pasta) | `C:\Services\FinOpsCollector` (mesmo padrão do BackupOps, `C:\Services\...`) |
| Coletor (Scheduled Task) | `AzureFinOps-Collect` |
| SQL Server / banco | `pir-sql-db01.swmintl.com` / `FinOps` (schema `cost`) |
| Storage dos exports FOCUS | `saprodlogseastus`, container e pasta em `AZURE_EXPORT_CONTAINER` / `AZURE_EXPORT_DIRECTORY` |
| Pasta de build (máquina de build) | `C:\Deploy\FinOps` (`Api\` e `Collector\`) |

### Requisitos do servidor

| Item | Detalhe |
|---|---|
| SO | Windows Server 2019 ou superior, no domínio |
| IIS | Com Windows Authentication (seção 3) |
| .NET 8 Hosting Bundle | Runtime .NET 8 **e** módulo do IIS (seção 3) |
| Python | 3.10 ou superior, com o launcher `py` (seção 3) |
| ODBC Driver 18 for SQL Server | Usado pelo coletor (`pyodbc`) |
| Rede de saída | HTTPS (443) para `login.microsoftonline.com`, `management.azure.com`, `prices.azure.com` e `<storage>.blob.core.windows.net` |
| Rede de entrada | 80 (e 443 após a Fase 6 do plano de segurança) dos usuários para o servidor |

A **máquina de build** (pode ser o seu PC) precisa do repositório, do .NET 8 SDK, do Node.js 22 LTS e, para os testes do
coletor, de Python 3.10+ com `pip install -r Data\AzureFinOps.Collect-Modulo1\requirements-dev.txt`. Os scripts de
deploy usam **PowerShell remoting** (`Invoke-Command`) e o compartilhamento `\\pir-app-iis01\c$`. Sem remoting, rode os
mesmos comandos diretamente no servidor.

### Informações a ter em mãos

| Item | Onde obter |
|---|---|
| Tenant ID, Client ID | Azure Portal > App registrations > app do FinOps |
| Client secret (**Value**) | Azure Portal > Certificates & secrets. O **Value**, não o *Secret ID*; só aparece na criação |
| Subscription ID do forecast | `AZURE_COSTMANAGEMENT_SCOPE` da API |
| IDs das subscriptions do Resource Graph | `az account list --query "[].{name:name, id:id}" -o table` |
| Logins SQL (API e coletor) | Criados na seção 1.2 |

O app registration precisa de: **Reader** e **Cost Management Reader** nas subscriptions, **Storage Blob Data Reader**
no storage dos exports e **Reservations Reader** no tenant (sem ela, o coletor pula as reservas e o restante funciona).

---

## 1. Banco de dados

Execute como administrador do SQL Server, da máquina de build.

### 1.1 Criar o banco e o schema

O schema vem das migrations do EF Core. Gere o script completo e idempotente e aplique:

```powershell
cd Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;TrustServerCertificate=True;'
dotnet ef migrations script --idempotent --output C:\Deploy\FinOps\schema.sql

sqlcmd -S pir-sql-db01.swmintl.com -E -b -Q "CREATE DATABASE FinOps"
sqlcmd -S pir-sql-db01.swmintl.com -E -d FinOps -b -f 65001 -i C:\Deploy\FinOps\schema.sql
```

Confira as migrations aplicadas (a última deve ser a mais nova de `Data\AzureFinOps.Data-Modulo0\Migrations`):

```sql
SELECT MigrationId FROM FinOps.cost.__EFMigrationsHistory ORDER BY MigrationId;
```

O script completo serve **só para criar um banco novo**. Um banco existente é atualizado com as migrations pendentes
([UPDATE.md](UPDATE.md), seção 2). Produção nunca aplica migrations sozinha.

### 1.2 Logins da aplicação

Um login para a API (só lê) e outro para o coletor (escreve só no que precisa). Gere senhas fortes e guarde-as no
cofre de senhas da equipe.

```sql
USE master;
CREATE LOGIN finops_api       WITH PASSWORD = '<senha forte>', CHECK_POLICY = ON;
CREATE LOGIN finops_collector WITH PASSWORD = '<senha forte>', CHECK_POLICY = ON;

USE FinOps;
CREATE USER finops_api       FOR LOGIN finops_api;
CREATE USER finops_collector FOR LOGIN finops_collector;

-- API: leitura
GRANT SELECT ON SCHEMA::cost TO finops_api;

-- Coletor: leitura + escrita só nas tabelas que ele mantém
GRANT SELECT ON SCHEMA::cost TO finops_collector;
GRANT INSERT, UPDATE, DELETE ON cost.Focus_Staging       TO finops_collector;
GRANT INSERT, UPDATE         ON cost.IngestionLog        TO finops_collector;
GRANT INSERT, UPDATE         ON cost.AzureInventory      TO finops_collector;
GRANT INSERT, DELETE         ON cost.AzureRetailPrice    TO finops_collector;
GRANT INSERT, UPDATE         ON cost.AzureCommitment     TO finops_collector;
GRANT EXECUTE ON cost.usp_MergeStagingToFact             TO finops_collector;  -- CostFact é escrita pela procedure
-- Custo por VM
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO finops_collector;
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO finops_collector;
GRANT INSERT, DELETE ON cost.VmBackupItem        TO finops_collector;
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO finops_collector;
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO finops_collector;
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO finops_collector;
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO finops_collector;
```

Nunca use `sa` nem um login `db_owner` na aplicação. Antes do go-live, rode uma coleta completa com o login do coletor:
qualquer `permission denied` aponta um GRANT que falta.

🔒 **Plano de segurança (Fase 2):** os dois logins SQL são trocados pela gMSA `SWMINTL\_svc_finops$` com Integrated
Security, com os mesmos GRANTs.

### 1.3 Backup

Inclua o banco `FinOps` no backup normal do SQL Server. O histórico de custo pode ser recarregado dos exports enquanto
eles existirem no storage, mas os snapshots diários de inventário de VM (`cost.VmInventorySnapshot` e relacionadas)
**existem só no banco**.

---

## 2. Build (na máquina de build)

Da raiz do repositório:

```powershell
git pull
.\deploy\scripts\build-release.ps1
```

O script roda os testes (.NET e, se houver pytest, Python), compila o Angular, publica a API com o frontend em
`wwwroot` e monta o pacote do coletor:

| Pasta | Conteúdo |
|---|---|
| `C:\Deploy\FinOps\Api` | API + `wwwroot`. **Sem `web.config` e sem `appsettings*.json`**: a configuração é só a do servidor |
| `C:\Deploy\FinOps\Collector` | `collect_azure_costs.py`, `vm_cost_allocation.py`, `run_collect.ps1`, `requirements.txt`, `env.example` |

Cada pasta tem um `version.txt` com o commit e a data do build. `-SkipTests` pula os testes (não recomendado).

> O antigo `Backend\scripts\publish-iis-site.ps1` foi substituído por este script. Ele exigia um `appsettings.json`
> na máquina de build e colocava o `web.config` com placeholders no pacote.

---

## 3. Servidor: IIS, .NET e Python (no `pir-app-iis01`, PowerShell elevado)

```powershell
# 3.1 IIS com Windows Authentication
Install-WindowsFeature Web-Server, Web-WebServer, Web-Common-Http, Web-Default-Doc, Web-Static-Content, Web-Http-Errors, `
  Web-Http-Logging, Web-Request-Monitor, Web-Stat-Compression, Web-Filtering, Web-Windows-Auth, Web-Mgmt-Console
```

Depois instale o **.NET 8 Hosting Bundle** (`https://aka.ms/dotnet/8.0/dotnet-hosting-win.exe`) **depois** do IIS:

```powershell
Start-Process C:\Temp\dotnet-hosting-win.exe -ArgumentList '/install /quiet /norestart OPT_NO_X86=1' -Wait
iisreset                         # só na instalação inicial: reinicia TODOS os sites do servidor
dotnet --list-runtimes           # Microsoft.AspNetCore.App 8.x e Microsoft.NETCore.App 8.x
```

Instale o **Python 3.10+** (para todos os usuários, com o launcher `py`) e o **ODBC Driver 18 for SQL Server**:

```powershell
py -3 --version
Get-OdbcDriver -Name 'ODBC Driver 18 for SQL Server' | Format-Table Name, Platform
```

---

## 4. Site IIS (no servidor, PowerShell elevado)

```powershell
Import-Module WebAdministration
New-Item -ItemType Directory -Force C:\inetpub\FinOps | Out-Null

# 4.1 App pool "No Managed Code" e site
New-WebAppPool -Name FinOps
Set-ItemProperty IIS:\AppPools\FinOps -Name managedRuntimeVersion -Value ''
New-Website -Name FinOps -PhysicalPath C:\inetpub\FinOps -ApplicationPool FinOps -Port 80 -HostHeader finops.swmintl.com
Get-Website FinOps | Format-Table Name, State, PhysicalPath, Bindings -AutoSize     # se ficar Stopped: conflito de binding
```

O app pool roda como `ApplicationPoolIdentity` (`IIS AppPool\FinOps`). 🔒 **Plano de segurança (Fase 5):** passa a
rodar como a gMSA.

**4.2 Autenticação do site (Windows ligado, Anonymous desligado).** Por PowerShell, **não** no `web.config` (lá causa
HTTP 500.19):

```powershell
$p = @{ PSPath = 'MACHINE/WEBROOT/APPHOST'; Location = 'FinOps' }
$f = 'system.webServer/security/authentication'
Set-WebConfigurationProperty @p -Filter "$f/anonymousAuthentication" -Name enabled -Value $false
Set-WebConfigurationProperty @p -Filter "$f/windowsAuthentication"   -Name enabled -Value $true
Stop-Website FinOps; Restart-WebAppPool FinOps; Start-Website FinOps
```

A API exige usuário autenticado em todas as rotas; só `/healthz` é liberado pela API (o IIS ainda pede credencial).

**4.3 Permissões da pasta.** O `web.config` terá segredos (seção 5): só administradores e o app pool leem a pasta.

```powershell
icacls C:\inetpub\FinOps /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' 'NT AUTHORITY\SYSTEM:(OI)(CI)F' 'IIS AppPool\FinOps:(OI)(CI)RX'
```

---

## 5. Configuração da API (no servidor)

Copie o template e preencha os `REPLACE_WITH_*`:

```powershell
Copy-Item deploy\iis\web.config.template \\pir-app-iis01\c$\inetpub\FinOps\web.config     # da máquina de build
notepad \\pir-app-iis01\c$\inetpub\FinOps\web.config
```

| Variável | Valor |
|---|---|
| `ASPNETCORE_ENVIRONMENT` | `Production` |
| `ConnectionStrings__AzureFinOps` | `Server=pir-sql-db01.swmintl.com;Database=FinOps;User Id=finops_api;Password=...;Encrypt=True;TrustServerCertificate=True;` |
| `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` | App registration (forecast) |
| `AZURE_COSTMANAGEMENT_SCOPE` | `subscriptions/<id>` (ou `providers/Microsoft.Management/managementGroups/<id>`) |

Esse `web.config` é **a cópia do servidor**: as atualizações nunca o sobrescrevem (`deploy-api.ps1` exclui `web.config`
e `appsettings*.json`). Ao salvar o arquivo, o app pool reinicia sozinho.

🔒 **Plano de segurança (Fases 3 e 5):** o secret e a senha saem do arquivo; ficam `KeyVault__Uri` e uma connection
string com Integrated Security.

---

## 6. Copiar a API + frontend

```powershell
robocopy C:\Deploy\FinOps\Api \\pir-app-iis01\c$\inetpub\FinOps /MIR /XF web.config appsettings*.json /XD logs
echo "robocopy exit code: $LASTEXITCODE"           # 0 a 7 = sucesso
Invoke-Command -ComputerName pir-app-iis01 { Import-Module WebAdministration; Start-WebAppPool FinOps; Start-Website FinOps }
```

Nas próximas vezes use `.\deploy\scripts\deploy-api.ps1` ([UPDATE.md](UPDATE.md), seção 4).

---

## 7. Coletor

**7.1 Copiar os arquivos** (da máquina de build):

```powershell
robocopy C:\Deploy\FinOps\Collector \\pir-app-iis01\c$\Services\FinOpsCollector /MIR /XF .env /XD .venv logs
Copy-Item deploy\scripts\install-collector-task.ps1 \\pir-app-iis01\c$\Services\
```

**7.2 Criar o `.env`** (no servidor) a partir de `env.example` e preencher. Obrigatórios:

| Variável | Valor |
|---|---|
| `AZURE_STORAGE_ACCOUNT_URL`, `AZURE_EXPORT_CONTAINER`, `AZURE_EXPORT_DIRECTORY` | Storage dos exports FOCUS |
| `AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS` | IDs das subscriptions, separados por vírgula (inclua as de `VM_COST_SUBSCRIPTIONS`) |
| `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` | App registration |
| `SQL_CONNECTION_STRING` | `Driver={ODBC Driver 18 for SQL Server};Server=pir-sql-db01.swmintl.com;Database=FinOps;Uid=finops_collector;Pwd=...;Encrypt=yes;TrustServerCertificate=yes;` |

As variáveis `VM_COST_*` (Custo por VM) têm padrão no `env.example`; ver
[PRODUCAO_COLETA.md](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md), seção 10.

```powershell
Copy-Item C:\Services\FinOpsCollector\env.example C:\Services\FinOpsCollector\.env
notepad C:\Services\FinOpsCollector\.env
# Só administradores e a conta da task leem a pasta (o .env tem segredos)
icacls C:\Services\FinOpsCollector /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' 'NT AUTHORITY\SYSTEM:(OI)(CI)F' '<DOMINIO\conta da task>:(OI)(CI)M'
```

**7.3 Ambiente Python e Scheduled Task** (no servidor, PowerShell elevado). O script cria a `.venv`, instala as
dependências e registra a task `AzureFinOps-Collect` (diária, padrão 06:00, limite de 2 h, 3 novas tentativas a cada
15 min). Ele pede a conta que executa a task, que precisa do direito *Log on as a batch job*:

```powershell
C:\Services\install-collector-task.ps1 -DailyAt '06:00'
```

🔒 **Plano de segurança (Fase 4):** a task passa a rodar como a gMSA, sem senha, e o `.env` fica sem segredos.

**7.4 Primeira execução:**

```powershell
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
Get-ChildItem C:\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Wait
#   espere: "Coleta finalizada com sucesso (sem erros)."
```

A primeira carga lê todos os exports do storage e pode levar bem mais que as execuções diárias.

---

## 8. Validação

```powershell
# 8.1 Site e API (de uma estação do domínio: no próprio servidor o loopback check pode dar 401)
curl.exe -s -o NUL -w "%{http_code}`n" --negotiate -u : http://finops.swmintl.com/healthz      # 200
curl.exe -s --negotiate -u : http://finops.swmintl.com/api/v1/vm-costs/periods                   # JSON (lista pode estar vazia)

# 8.2 Coletor
Get-ScheduledTask -TaskName 'AzureFinOps-Collect' | Get-ScheduledTaskInfo | Format-List LastRunTime, LastTaskResult, NextRunTime
#   LastTaskResult 0 = sucesso; 2 = terminou com erros (ver o log)
```

```sql
-- 8.3 Dados
SELECT TOP 5 BlobPath, Status, RowsLoaded, FinishedAtUtc FROM cost.IngestionLog ORDER BY IngestionId DESC;
SELECT BillingPeriod, COUNT(*) AS Linhas, SUM(BilledCost) AS Billed FROM cost.CostFact GROUP BY BillingPeriod ORDER BY 1 DESC;
SELECT BillingPeriod, Status, InventoryCoverage, StatusMessage FROM cost.VmCostPeriodSummary ORDER BY 1 DESC;
```

Abra `http://finops.swmintl.com/` e confira Main, Category, AHB, Reservations e VM Cost.

---

## 9. Atualizações

Ver **[UPDATE.md](UPDATE.md)**. Sempre nesta ordem: **banco → coletor → API + frontend**. Resumo dos comandos em
[UPDATE_SUM.md](UPDATE_SUM.md).

---

## 10. Solução de problemas

| Sintoma | Causa provável | Correção |
|---|---|---|
| **500.19** ao abrir o site | `web.config` inválido, bloco de autenticação no `web.config` ou Hosting Bundle ausente | Comparar com `deploy\iis\web.config.template`; refazer 4.2; `appcmd list modules` deve listar `AspNetCoreModuleV2` |
| **500.30** ao abrir o site | Connection string errada ou login SQL sem acesso | No `web.config`, `stdoutLogEnabled="true"`, criar a pasta `logs` com escrita para o app pool, reabrir e ler `logs\stdout*` |
| **404 / página padrão do IIS** | Hosting Bundle instalado antes do IIS | Reinstalar o Hosting Bundle e `iisreset` fora do horário |
| **401** repetido / pede senha | Endereço fora da zona *Local intranet* | Adicionar `http://finops.swmintl.com` à zona *Local intranet* (GPO) |
| **401** só testando no próprio servidor | Loopback check do Windows | Testar de uma estação |
| Frontend não atualiza | Cache do navegador | Ctrl+F5 |
| Chamadas em `/api/api/...` | Base da API duplicada no frontend | O frontend usa `/api/v1` uma única vez |
| Task com `LastTaskResult` 2 | Coleta terminou com erros | Ler o log em `C:\Services\FinOpsCollector\logs`, bloco `Erros na execucao` |
| `Python da virtualenv nao encontrado` no log | `.venv` não criada | Rodar `install-collector-task.ps1` |
| `Login failed for user` no log do coletor | Login/senha do `.env` errados | Conferir `SQL_CONNECTION_STRING` e a seção 1.2 |
| `invalid_client` / `AADSTS7000215` | *Secret ID* em vez do **Value**, ou secret expirado | Criar novo secret no app registration e atualizar `.env` e `web.config` |
| `AuthorizationFailed` (Resource Graph / Reservations) | Falta Reader / Reservations Reader | Seção 0, permissões do app registration |
| `permission denied` em tabela `cost.*` | GRANT faltando | Seção 1.2 |
