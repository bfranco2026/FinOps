# FinOps — Guia de atualização

Como atualizar o FinOps já instalado ([DEPLOY.md](DEPLOY.md)). Só os comandos: **[UPDATE_SUM.md](UPDATE_SUM.md)**.

Sempre nesta ordem: **código e pacote → banco → coletor → API + frontend**. Tudo roda da máquina de build, num
PowerShell **fora do VS Code** (seção 7).

| | |
|---|---|
| Servidor | `pir-app-iis01` (site `FinOps` em `C:\inetpub\FinOps`, coletor em `C:\Services\FinOpsCollector`) |
| SQL | `pir-sql-db01.swmintl.com`, banco `FinOps` |
| Site | `https://finops.swmintl.com` (o endereço antigo `http://...:8080` redireciona) |
| Pacote | `C:\Deploy\FinOps\Api` e `C:\Deploy\FinOps\Collector` |

---

## 1. O que mudou

```powershell
cd D:\GitRepo\FinOps
git pull
Get-Content \\pir-app-iis01\c$\inetpub\FinOps\version.txt                 # commit implantado hoje
git --no-pager log --oneline <commit-implantado>..HEAD --stat -- Backend Frontend Data deploy
```

| Mudou | Atualizar |
|---|---|
| `Data\AzureFinOps.Data-Modulo0\Migrations` | Banco (seção 3) |
| `Data\AzureFinOps.Collect-Modulo1\*.py`, `run_collect.ps1`, `requirements.txt` | Coletor (seção 4) |
| `Backend\` ou `Data\AzureFinOps.Data-Modulo0` (sem migration) | API + frontend (seção 5) |
| Só `Frontend\` | Só frontend (seção 5.3) |
| `env.example`, `install-collector-task.ps1` ou `web.config.template` | Ver 4.2 e 5.2: a configuração do servidor não é sobrescrita |

O site fica fora do ar cerca de um minuto na atualização da API. A coleta não é afetada.

## 2. Pacote

```powershell
.\deploy\scripts\build-release.ps1          # testes + build; -SkipTests pula os testes
```

Gera `C:\Deploy\FinOps\Api` (API + Angular em `wwwroot`, **sem** `web.config` e `appsettings`) e
`C:\Deploy\FinOps\Collector`. Cada pasta tem um `version.txt` com o commit. Se ele disser
`com alteracoes nao commitadas`, commite antes: o pacote precisa corresponder a um commit.

## 3. Banco (só se houver migration nova)

Precisa de um login com **db_owner** (ou db_ddladmin) no `FinOps`: um login SQL como o `appuser`, ou a sua conta
Windows se o DBA a liberar. A gMSA da aplicação não altera estrutura, de propósito. O EF tool é instalado uma vez:
`dotnet tool install --global dotnet-ef --version 8.*`.

```powershell
cd D:\GitRepo\FinOps\Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=pir-sql-db01;Database=FinOps;User Id=<login>;Password=<senha>;TrustServerCertificate=True;'

# 1. Backup (D:\Backups é uma pasta do SQL Server). Não precisa de sqlcmd.
$c = New-Object System.Data.SqlClient.SqlConnection $env:AZUREFINOPS_CONNSTRING; $c.Open()
$cmd = $c.CreateCommand(); $cmd.CommandTimeout = 0
$cmd.CommandText = "BACKUP DATABASE FinOps TO DISK = N'D:\Backups\FinOps-antes-update-$(Get-Date -Format 'yyyyMMdd-HHmm').bak' WITH COPY_ONLY, COMPRESSION, CHECKSUM"
$cmd.ExecuteNonQuery() | Out-Null; $c.Close(); 'Backup ok'

# 2. Pendentes: as marcadas (Pending) serão aplicadas
dotnet ef migrations list

# 3. A pendente remove ou altera estrutura? Nada impresso = só acrescenta
Select-String Migrations\<migration-pendente>.cs -Pattern 'DropColumn|DropTable|AlterColumn|RenameColumn|RenameTable|DropIndex'

# 4. Aplicar
dotnet ef database update
```

No passo 3, ignore o que estiver no método `Down()`: ele sempre remove, para desfazer. Se o `Up()` remove ou altera
estrutura, não há rollback do banco sem o backup do passo 1.

Conferir (SSMS): `SELECT TOP 3 MigrationId FROM FinOps.cost.__EFMigrationsHistory ORDER BY MigrationId DESC;`

**Objeto novo que o coletor usa** pede permissão para a gMSA. A release diz quais:

```sql
USE FinOps;
GRANT EXECUTE ON cost.<procedure_nova> TO [SWMINTL\_svc_finops$];          -- procedure: sempre precisa
GRANT INSERT, DELETE ON cost.<tabela_nova> TO [SWMINTL\_svc_finops$];      -- tabela: ver DEPLOY.md §2.2
```

> **Problema conhecido:** `20260902000000_RefreshResourceCategoryReservationAndVmRules.cs` não tem o atributo
> `[Migration]` e o EF não a aplica. Ela só recriava a view `cost.vw_ResourceCategoryCost`. Corrigir numa release
> própria, conferindo antes a definição da view em produção.

## 4. Coletor

### 4.1 Atualizar

```powershell
cd D:\GitRepo\FinOps
.\deploy\scripts\deploy-collector.ps1
```

O script desabilita a task, espera a coleta em andamento terminar, guarda a versão atual em
`C:\Services\FinOpsCollector.old`, copia o pacote (preservando `.env`, `.venv` e `logs`), roda o `pip install` e
habilita a task. Se algo falhar, a task fica **desabilitada** e o script avisa.

Rode a task e leia o fim do log:

```powershell
Invoke-Command -ComputerName pir-app-iis01 { Start-ScheduledTask -TaskName 'AzureFinOps-Collect' }
Get-ChildItem \\pir-app-iis01\c$\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Tail 20
```

Espere `Coleta finalizada com sucesso (sem erros).`. Se vier `finalizada com erros`, o bloco `Erros na execucao` diz
qual parte falhou (seção 7). Rode sempre **pela task**: ela usa a gMSA, e o `run_collect.ps1` rodado à mão usa a sua
conta.

### 4.2 Quando `env.example` ou `install-collector-task.ps1` mudaram

```powershell
# Variáveis do exemplo que faltam no .env do servidor (<=)
Compare-Object (Get-Content Data\AzureFinOps.Collect-Modulo1\env.example | Where-Object { $_ -match '^\w+=' } | ForEach-Object { ($_ -split '=')[0] }) `
               (Get-Content \\pir-app-iis01\c$\Services\FinOpsCollector\.env | Where-Object { $_ -match '^\w+=' } | ForEach-Object { ($_ -split '=')[0] })

# Script da task: copie e rode no servidor, elevado (mantém os horários)
Copy-Item deploy\scripts\install-collector-task.ps1 \\pir-app-iis01\c$\Services\ -Force
#   C:\Services\install-collector-task.ps1 -CopyTriggersFrom 'AzureFinOps-Collect'
```

## 5. API + frontend

### 5.1 Atualizar

```powershell
cd D:\GitRepo\FinOps
.\deploy\scripts\deploy-api.ps1
```

O script para **só** o site e o pool do FinOps, guarda a versão atual em `C:\inetpub\FinOps.old`, copia o pacote
(preservando `web.config`, `appsettings*.json` e `logs`) e inicia o pool e o site, mesmo se a cópia falhar.

Conferir, de uma estação do domínio:

```powershell
curl.exe -k -s -o NUL -w "%{http_code}`n" --negotiate -u : https://finops.swmintl.com/healthz   # 200
Get-Content \\pir-app-iis01\c$\inetpub\FinOps\version.txt                                      # commit novo
```

Abra o site com **Ctrl+F5**: o navegador pode manter o JavaScript anterior.

### 5.2 Quando o `web.config.template` mudou

O `web.config` do servidor tem a lista de usuários com acesso e nunca é sobrescrito. Compare e aplique só a mudança, à
mão. O pool reinicia ao salvar:

```powershell
Compare-Object (Get-Content deploy\iis\web.config.template) (Get-Content \\pir-app-iis01\c$\inetpub\FinOps\web.config)
```

### 5.3 Só frontend

```powershell
.\deploy\scripts\build-release.ps1 -SkipTests
.\deploy\scripts\deploy-api.ps1 -FrontendOnly       # copia só o wwwroot; a API continua no ar
```

## 6. Depois da atualização

- [ ] Fim do log do coletor sem `Erros na execucao` (ou só os conhecidos da seção 7).
- [ ] `https://finops.swmintl.com` abre e os dashboards mostram dados atuais.
- [ ] Anote o commit implantado e a última migration.
- [ ] Apague as pastas `.old` no servidor depois de alguns dias sem problemas.

**Rollback:**

| Parte | Como |
|---|---|
| Coletor | No servidor: `Disable-ScheduledTask AzureFinOps-Collect`; `robocopy C:\Services\FinOpsCollector.old C:\Services\FinOpsCollector /MIR /XF .env /XD .venv logs`; `.venv\Scripts\python.exe -m pip install -r requirements.txt`; `Enable-ScheduledTask AzureFinOps-Collect` |
| API + frontend | No servidor: `$pool = (Get-Website FinOps).applicationPool`; `Stop-Website FinOps`; `robocopy C:\inetpub\FinOps.old C:\inetpub\FinOps /MIR /XF web.config appsettings*.json /XD logs`; `Restart-WebAppPool $pool`; `Start-Website FinOps` |
| Banco | Migration só aditiva: não volte, a versão anterior funciona no schema novo. Se ela removeu ou alterou estrutura, restaure o backup da seção 3 (perde os snapshots de VM coletados depois dele) |

## 7. Erros comuns

| Erro | Causa | O que fazer |
|---|---|---|
| `MSB4062 ... Microsoft.NET.ProjectData.Tasks ... System.Runtime, Version=10.0.0.0` no build ou no `dotnet ef` (`Build failed`) | Terminal do VS Code: o C# Dev Kit injeta tarefas do MSBuild do .NET 10 | Use um PowerShell fora do VS Code |
| `Login failed for user '...'` no `dotnet ef` | O login da connection string não tem acesso ao `FinOps` | Use um login com db_owner (seção 3) |
| Log do coletor: `EXECUTE permission was denied on the object 'usp_...'` | Falta `GRANT EXECUTE` para a gMSA (db_datareader/db_datawriter não cobrem procedures) | `GRANT EXECUTE ON cost.<procedure> TO [SWMINTL\_svc_finops$]` e rode a task de novo: os blobs com erro são recarregados |
| Log: `permission denied` em tabela `cost.*` | Falta GRANT na tabela | [DEPLOY.md §2.2](DEPLOY.md#22-acesso-da-gmsa) |
| Log: `Falha na coleta de retail pricing: HTTP Error 429` | Limite de requisições da API de preços da Microsoft | Nada: a próxima execução tenta de novo. Só investigue se repetir todos os dias |
| Log: `Savings Plans nao coletados ... (403)` | App registration sem leitura de Savings Plans | Aviso: as reservas são coletadas normalmente |
| Log: `Custo por VM 2026xx: mes nao consolidado` para meses antes de 08/2026 | Esses meses foram carregados antes da versão 2 | Esperado: o Custo por VM começa em 08/2026 |
| Site 500.30, 500.19 ou 401 | Configuração do IIS ou do `web.config` | [DEPLOY.md §12](DEPLOY.md#12-solução-de-problemas) |

## 8. Migration nova (para desenvolvedores)

- `dotnet ef migrations add <Nome>` em `Data\AzureFinOps.Data-Modulo0`; confira que o `Up()` só tem o esperado. Views
  e procedures entram com `migrationBuilder.Sql(SqlResource.Read(...))`, como as existentes.
- Prefira migrations **só aditivas**: o banco pode ser atualizado antes da aplicação e não precisa de rollback.
- Se a migration reaplica um `.sql` que mudou, guarde a versão anterior em `Sql\...\History\` para o `Down()`.
- Objeto novo que o coletor escreve ou executa: inclua o GRANT na [DEPLOY.md §2.2](DEPLOY.md#22-acesso-da-gmsa) e
  avise na release.
