# FinOps — Guia de atualização

Como atualizar um ambiente já instalado ([DEPLOY.md](DEPLOY.md)): **banco** (migrations do EF Core), **coletor** e
**API + frontend**. Servidor: `pir-app-iis01`; SQL Server: `pir-sql-db01.swmintl.com`; site: `http://finops.swmintl.com`.
Resumo só com os comandos: [UPDATE_SUM.md](UPDATE_SUM.md).

> O script completo do schema (`migrations script --idempotent` sem argumentos) é **só para criar um banco novo**. Um
> banco existente é atualizado com as migrations que faltam (seção 2).

**Atualizando para a release do Custo por VM? Comece pela [seção 0](#0-esta-release-custo-por-vm-e-coletor-em-cservices)**.

Reserve de 15 a 30 minutos (mais a recarga da seção 0, passo 5). Rode tudo da **máquina de build** (repositório,
.NET 8 SDK, Node.js 22 LTS), exceto onde o passo diz "no servidor". Os comandos com `Invoke-Command` precisam de
PowerShell remoting para o `pir-app-iis01`; sem ele, rode os mesmos comandos no servidor, em PowerShell elevado.

---

## 0. Esta release: Custo por VM e coletor em `C:\Services`

**O que muda.**
- **Banco:** uma migration só aditiva (`AddVmCostAllocation`): colunas novas anuláveis em `CostFact`, `Focus_Staging` e
  `IngestionLog`, 7 tabelas novas, a view `vw_VmCostPerVm` e a procedure de merge gravando 3 colunas a mais. O
  `RowHash` não muda.
- **Coletor:**
  - código novo: snapshot diário do inventário de VM e alocação mensal do Custo por VM;
  - **pasta nova** `C:\Services\FinOpsCollector`, no lugar de `C:\FinOps\AzureFinOps.Collect-Modulo1`;
  - **task nova** `AzureFinOps-Collect`, no lugar de `AzurreFinOps Collect`.
- **API + frontend:** a tela nova **VM Cost** e os endpoints `/api/v1/vm-costs/*`.

**O que não muda.** Os dashboards existentes (Main, Category, AHB, Reservations) e os números deles. As credenciais,
o `.env`, o `web.config` e o site IIS também não mudam.

**Seguro enquanto roda.** A migration só cria tabelas e colunas anuláveis, então a versão atual do coletor e da API
continua funcionando no schema novo até o deploy das versões novas. O inverso não vale: o coletor novo grava colunas
que só existem depois da migration. **Ordem: banco → coletor → API + frontend → recarga.**

### Passo 1. Código e pacote (máquina de build)

```powershell
cd D:\GitRepo\FinOps
git pull
.\deploy\scripts\build-release.ps1          # testes + C:\Deploy\FinOps\Api e \Collector
```

### Passo 2. Banco (máquina de build; sua conta precisa de db_owner ou db_ddladmin no `FinOps`)

Faça a seção 2 inteira (backup, lista, conferência e update). Depois conceda ao **login do coletor** (o `Uid` de
`SQL_CONNECTION_STRING` no `.env` do servidor) as permissões das tabelas novas:

```sql
USE FinOps;
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO [<login do coletor>];
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO [<login do coletor>];
GRANT INSERT, DELETE ON cost.VmBackupItem        TO [<login do coletor>];
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO [<login do coletor>];
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO [<login do coletor>];
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO [<login do coletor>];
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO [<login do coletor>];
```

O coletor também precisa ler (`SELECT`) as tabelas novas, e a API precisa ler a view e as tabelas de resultado. Se os
dois logins são `db_owner`, `db_datareader` ou têm `SELECT ON SCHEMA::cost`, nada a fazer. Confira:

```sql
SELECT dp.name, r.name AS role_name
FROM sys.database_principals dp
LEFT JOIN sys.database_role_members rm ON rm.member_principal_id = dp.principal_id
LEFT JOIN sys.database_principals r ON r.principal_id = rm.role_principal_id
WHERE dp.name IN ('<login do coletor>', '<login da API>');
SELECT grantee_principal_id, permission_name, class_desc FROM sys.database_permissions
WHERE grantee_principal_id IN (DATABASE_PRINCIPAL_ID('<login do coletor>'), DATABASE_PRINCIPAL_ID('<login da API>'))
  AND class_desc = 'SCHEMA';
```

### Passo 3. Coletor: mudar para `C:\Services\FinOpsCollector` (uma vez)

Nas próximas releases, o coletor é atualizado com `deploy-collector.ps1` (seção 3). Nesta, a pasta e a task mudam.

**3a. Parar a task antiga** (no servidor, PowerShell elevado):

```powershell
$old = 'AzurreFinOps Collect'
(Get-ScheduledTask -TaskName $old).Principal | Format-List UserId, LogonType     # anote a conta: a task nova usa a mesma
Disable-ScheduledTask -TaskName $old | Out-Null
while (Get-CimInstance Win32_Process -Filter "Name = 'python.exe'" | Where-Object CommandLine -like '*AzureFinOps.Collect-Modulo1*') {
  'Coleta em andamento; aguardando...'; Start-Sleep 30 }
```

**3b. Copiar o pacote e o `.env`** (da máquina de build):

```powershell
robocopy C:\Deploy\FinOps\Collector \\pir-app-iis01\c$\Services\FinOpsCollector /MIR /XF .env /XD .venv logs
Copy-Item deploy\scripts\install-collector-task.ps1 \\pir-app-iis01\c$\Services\
Copy-Item \\pir-app-iis01\c$\FinOps\AzureFinOps.Collect-Modulo1\.env \\pir-app-iis01\c$\Services\FinOpsCollector\.env
```

A `.venv` antiga **não** é copiada (ela guarda caminhos absolutos da pasta antiga); o script cria outra.

**3c. Permissões, ambiente Python e task nova** (no servidor, PowerShell elevado). A task nova reaproveita os horários
da antiga; informe a mesma conta anotada em 3a:

```powershell
icacls C:\Services\FinOpsCollector /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' 'NT AUTHORITY\SYSTEM:(OI)(CI)F' '<conta da task>:(OI)(CI)M'
C:\Services\install-collector-task.ps1 -CopyTriggersFrom 'AzurreFinOps Collect'
```

**3d. Testar a task nova:**

```powershell
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
Get-ChildItem C:\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Wait
```

Resultado esperado **nesta primeira execução**:
- A coleta FOCUS, o inventário, o retail pricing e os commitments terminam sem erro.
- Aparece `Snapshot de VM ...: vms=N` (N próximo de 74).
- Aparece `vmCostError=1`, com ago–nov/2026 `Inconsistent` e a mensagem "blob(s) da CostFact carregados sem
  ConsumedQuantity/SkuMeter". **É o esperado**: esses meses foram carregados antes das colunas novas e são corrigidos
  pela recarga do passo 5. Por isso a task termina com código 2 nesta execução. As execuções seguintes não repetem o
  erro (o mês só é recalculado quando há carga nova).

**3e. Remover a task antiga** (só depois de 3d dar certo):

```powershell
Unregister-ScheduledTask -TaskName 'AzurreFinOps Collect' -Confirm:$false
```

Mantenha `C:\FinOps\AzureFinOps.Collect-Modulo1` por alguns dias para consulta dos logs antigos. Depois **apague a
pasta**: ela tem uma cópia do `.env`, com segredos.

### Passo 4. API + frontend

Seção 4 (`.\deploy\scripts\deploy-api.ps1`). Depois, abra o site com Ctrl+F5: o menu tem **VM Cost**. Até a recarga,
a tela mostra "Nenhum mês consolidado disponível ainda.".

### Passo 5. Recarga de ago–nov/2026 (fora do horário de uso)

Siga [PRODUCAO_COLETA.md, seção 10.3](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md), **um mês por vez**
(202608, 202609, 202610, 202611). Ela guarda os totais da `CostFact`, apaga as linhas dos blobs do mês, recarrega e
confere que os totais ficaram **idênticos** (é o que garante que os dashboards existentes não mudaram). Para executar a
coleta nessa seção, no servidor:

```powershell
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'      # ou: cd C:\Services\FinOpsCollector; .\run_collect.ps1
```

### Passo 6. Conferência final

```sql
SELECT BillingPeriod, Status, TotalBilled, Allocated, Unallocated, Difference, InventoryCoverage, StatusMessage
FROM cost.VmCostPeriodSummary ORDER BY BillingPeriod;
```

- [ ] 202608 a 202611 com `Status = Published`, `Difference` entre -0,01 e 0,01 e `InventoryCoverage = LaterSnapshot`.
- [ ] A tela VM Cost mostra os 4 meses, com o aviso "Inventário de referência: snapshot de ... (posterior ao mês)".
- [ ] Main, Category, AHB e Reservations mostram os mesmos números de antes (a conferência do passo 5 já garante).
- [ ] Opcional: comparar 2026-11 com o Excel do VMInventory (`Cost_per_VM_2026-11.xlsx`). Divergências esperadas estão
      em [Metodologia_Custo_por_VM.md](../Docs/Metodologia_Custo_por_VM.md).
- [ ] Dezembro/2026 aparece sozinho a partir de 06/01/2027.
- [ ] Seção 7.

---

## 1. Antes de começar

### 1.1 Decidir o que atualizar

```powershell
git pull
git --no-pager log --oneline <commit-implantado>..HEAD --stat -- Backend Frontend Data deploy
```

`<commit-implantado>` é o que você anotou na última atualização (seção 7). Também está em `version.txt` no servidor
(`\\pir-app-iis01\c$\inetpub\FinOps\version.txt` e `\\pir-app-iis01\c$\Services\FinOpsCollector\version.txt`).

| O que mudou | Atualizar | Seção |
|---|---|---|
| `Data\AzureFinOps.Data-Modulo0\Migrations` (migration nova) | Banco | 2 |
| `Data\AzureFinOps.Collect-Modulo1\*.py`, `run_collect.ps1`, `requirements.txt` | Coletor | 3 |
| `Data\AzureFinOps.Collect-Modulo1\env.example` | Compare com o `.env` do servidor (3.3) | 3 |
| `Backend\...` | API + frontend | 4 |
| `Data\AzureFinOps.Data-Modulo0\Entities` ou `Configurations` (sem migration) | API + frontend (a API usa o projeto Data) | 4 |
| Só `Frontend\...` | Só frontend | 5 |
| `deploy\iis\web.config.template` | Compare com o `web.config` do servidor (4.2) | 4 |

Quando mais de uma se aplica, sempre nesta ordem: **banco → coletor → API/frontend**.

### 1.2 Avisar os usuários (opcional)

O site fica fora do ar por cerca de um minuto numa atualização completa da API (seção 4). A coleta não é afetada.

---

## 2. Banco (migrations do EF Core)

Faça **antes** de publicar a aplicação nova. Da máquina de build. Requer o EF tool uma vez
(`dotnet tool install --global dotnet-ef --version 8.*`), e a **sua** conta Windows precisa de **db_owner** ou
**db_ddladmin** no `FinOps`: os logins da aplicação só leem e escrevem, de propósito.

```powershell
cd Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;TrustServerCertificate=True;'

# 1. Backup (a pasta precisa existir NO SQL Server; COPY_ONLY não interfere na cadeia de backup normal)
sqlcmd -S pir-sql-db01.swmintl.com -E -b -Q "BACKUP DATABASE FinOps TO DISK = N'D:\Backups\FinOps-antes-update-$(Get-Date -Format 'yyyyMMdd-HHmm').bak' WITH COPY_ONLY, COMPRESSION, CHECKSUM"

# 2. O que está pendente? As marcadas (Pending) serão aplicadas; nenhuma marcada = nada a fazer, pule para a seção 3
dotnet ef migrations list

# 3. Conferir o que as pendentes fazem (nada impresso = só acrescentam)
Select-String Migrations\<migration-pendente>.cs -Pattern 'DropColumn|DropTable|AlterColumn|RenameColumn|RenameTable|DropIndex' | Where-Object { $_.Line -notmatch 'protected override void Down' }

# 4. Atualizar: aplica só as pendentes
dotnet ef database update
```

No passo 3, olhe só as linhas do método `Up()`: o `Down()` sempre tem `DropTable`/`DropColumn` para desfazer. Se o
`Up()` altera ou remove estrutura, faça o update logo antes do deploy das versões novas e não planeje rollback do banco.

Confira:

```sql
SELECT TOP 3 MigrationId, ProductVersion FROM FinOps.cost.__EFMigrationsHistory ORDER BY MigrationId DESC;
```

*Para um DBA, ou para revisar o SQL antes:* gere o script só das pendentes e aplique com `sqlcmd`:
`dotnet ef migrations script <última migration aplicada> --idempotent -o C:\Deploy\FinOps\update.sql` (a última aplicada
é a primeira linha da consulta acima) e `sqlcmd -S pir-sql-db01.swmintl.com -E -d FinOps -b -f 65001 -i C:\Deploy\FinOps\update.sql`.

> **Problema conhecido:** `20260902000000_RefreshResourceCategoryReservationAndVmRules.cs` não tem o atributo
> `[Migration]`, então o EF não a lista nem a aplica. Ela só recriava a view `cost.vw_ResourceCategoryCost`. Não
> afeta esta atualização; corrigir numa release própria, conferindo antes a definição da view em produção.

---

## 3. Coletor

O `.env` (configuração e segredos), a `.venv` e os `logs` ficam **no servidor** e não são tocados pela cópia.

### 3.1 Atualizar

```powershell
.\deploy\scripts\build-release.ps1              # se ainda não gerou o pacote
.\deploy\scripts\deploy-collector.ps1
```

O script desabilita a task `AzureFinOps-Collect`, espera a coleta em andamento terminar, guarda a versão atual em
`C:\Services\FinOpsCollector.old`, copia o pacote (`/MIR`, preservando `.env`, `.venv` e `logs`), roda
`pip install -r requirements.txt` e habilita a task. Se algo falhar, a task fica **desabilitada** e o script avisa.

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

### 3.3 Quando o `env.example` mudou

Variáveis novas têm padrão no código, mas confira se a release pede um valor diferente:

```powershell
Compare-Object (Get-Content Data\AzureFinOps.Collect-Modulo1\env.example | Where-Object { $_ -match '^\w+=' } | ForEach-Object { ($_ -split '=')[0] }) `
               (Get-Content \\pir-app-iis01\c$\Services\FinOpsCollector\.env | Where-Object { $_ -match '^\w+=' } | ForEach-Object { ($_ -split '=')[0] })
```

`<=` = variável que existe no exemplo e não no `.env` do servidor.

---

## 4. API + frontend (completo)

O Angular vai no `wwwroot` da API, então o pacote da API já contém o frontend.

### 4.1 Atualizar

```powershell
.\deploy\scripts\build-release.ps1              # se ainda não gerou o pacote
.\deploy\scripts\deploy-api.ps1
```

O script confere que o site `FinOps` aponta para `C:\inetpub\FinOps`, para **só** esse site e o app pool dele (nada de
`iisreset`: o servidor tem outros sites), guarda a versão atual em `C:\inetpub\FinOps.old`, copia o pacote com
`/MIR /XF web.config appsettings*.json /XD logs` e inicia o pool e o site, mesmo se a cópia falhar.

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

O `web.config` do servidor não é substituído. Compare e aplique a mudança à mão (o pool reinicia ao salvar):

```powershell
Compare-Object (Get-Content deploy\iis\web.config.template) (Get-Content \\pir-app-iis01\c$\inetpub\FinOps\web.config)
```

### 4.3 Conferir

```powershell
curl.exe -s -o NUL -w "%{http_code}`n" --negotiate -u : http://finops.swmintl.com/healthz          # 200
curl.exe -s --negotiate -u : http://finops.swmintl.com/api/v1/vm-costs/periods                        # JSON
Get-Content \\pir-app-iis01\c$\inetpub\FinOps\version.txt                                             # commit implantado
```

Abra o site com **Ctrl+F5** (o navegador pode manter o JavaScript anterior).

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
| **Coletor** | No servidor: `Disable-ScheduledTask AzureFinOps-Collect`, `robocopy C:\Services\FinOpsCollector.old C:\Services\FinOpsCollector /MIR /XF .env /XD .venv logs`, `.venv\Scripts\python.exe -m pip install -r requirements.txt`, `Enable-ScheduledTask AzureFinOps-Collect` |
| **API + frontend** | Pare o site e o pool como em 4.1, `robocopy C:\inetpub\FinOps.old C:\inetpub\FinOps /MIR /XF web.config appsettings*.json /XD logs`, inicie os dois |
| **Só frontend** | `git checkout <commit-anterior>`, `build-release.ps1 -SkipTests`, `deploy-api.ps1 -FrontendOnly` |
| **Banco** | Normalmente **não** volte uma migration só aditiva: a aplicação anterior funciona no schema novo. Se a migration alterou ou removeu estrutura (conferência da seção 2), restaure o backup da seção 2 junto com as pastas `.old`. O restore perde o que foi coletado depois do backup; a coleta seguinte recarrega o mês corrente dos exports, mas os **snapshots de inventário de VM** desse intervalo se perdem |

**Rollback desta release (seção 0):** reabilite a task antiga (`Enable-ScheduledTask 'AzurreFinOps Collect'`, se ainda
não foi removida, e desabilite `AzureFinOps-Collect`), e faça o rollback da API. O banco pode ficar como está: o coletor
e a API antigos ignoram as colunas e tabelas novas.

---

## 7. Depois de toda atualização

- [ ] `Get-ScheduledTask AzureFinOps-Collect` está *Ready* e a última execução terminou com `LastTaskResult` 0.
- [ ] `http://finops.swmintl.com/` abre e os dashboards mostram dados atuais.
- [ ] Anote o commit implantado (`git rev-parse --short HEAD`), a data e a última migration: é o `<commit-implantado>`
      da seção 1.1 na próxima vez.
- [ ] Apague as pastas `.old` depois de alguns dias sem problemas.

## 8. Publicando uma migration nova (para desenvolvedores)

- Gere com `dotnet ef migrations add <Nome>` em `Data\AzureFinOps.Data-Modulo0` e confira que o `Up()` só tem o
  esperado. Views e procedures entram com `migrationBuilder.Sql(SqlResource.Read(...))`, no padrão das existentes.
- Prefira migrations **só aditivas** (colunas anuláveis, tabelas novas): elas permitem atualizar o banco antes da
  aplicação e dispensam rollback do banco.
- Se a migration reaplica um `.sql` que mudou, guarde a versão anterior em `Sql\...\History\` para o `Down()` (exemplo:
  `AddVmCostAllocation`).
- Descreva na seção 0 deste guia o que a release muda, a ordem e o que conferir.
