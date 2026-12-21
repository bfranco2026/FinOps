# Modulo 1 - Coleta em Producao

Este guia cobre somente a operacao de coleta (Blob -> SQL) em ambiente de producao.

> **Instalacao e atualizacao:** use [deploy/DEPLOY.md](../../deploy/DEPLOY.md) (secao 7) e
> [deploy/UPDATE.md](../../deploy/UPDATE.md) (secao 3). Os scripts `deploy/scripts/install-collector-task.ps1`
> e `deploy-collector.ps1` fazem as secoes 2 e 5 abaixo. Task padrao: `AzureFinOps-Collect`.

## 1. Pre-requisitos do servidor

1. Windows Server com acesso de rede ao SQL Server e ao Azure Blob Storage.
2. Python 3.10 instalado.
3. ODBC Driver 18 for SQL Server instalado.
4. Codigo do modulo em `C:\Services\FinOpsCollector` (padrao; antes `C:\FinOps\AzureFinOps.Collect-Modulo1`).
5. Identidade com permissoes:
   - Storage Blob Data Reader (ou Contributor) no container de export.
   - Permissao de escrita no banco (tabelas `cost.Focus_Staging`, `cost.IngestionLog` e execucao da procedure de merge).
   - `Reader` nas subscriptions alvo.
   - Permissao de leitura do Azure Resource Graph para consultar o inventario.

## 2. Preparar ambiente Python (uma vez por servidor)

No diretorio do modulo 1:

```powershell
cd C:\Services\FinOpsCollector
py -3.10 -m venv .venv
.venv\Scripts\python.exe -m pip install --upgrade pip
.venv\Scripts\python.exe -m pip install -r requirements.txt
```

## 3. Configurar variaveis de ambiente

1. Criar o arquivo `.env` a partir de `env.example`.
2. Preencher obrigatoriamente:

```env
AZURE_STORAGE_ACCOUNT_URL=https://<storage>.blob.core.windows.net
AZURE_EXPORT_CONTAINER=costanalysis
AZURE_EXPORT_DIRECTORY=exports
AZURE_RESOURCE_GRAPH_SCOPE=/subscriptions
AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS=<subscription-id-1>,<subscription-id-2>
RESOURCE_GRAPH_BATCH_SIZE=1000
AZURE_TENANT_ID=<tenant-id>
AZURE_CLIENT_ID=<client-id>
AZURE_CLIENT_SECRET=<client-secret>
SQL_CONNECTION_STRING=Driver={ODBC Driver 18 for SQL Server};Server=<server>;Database=<db>;Uid=<user>;Pwd=<password>;Encrypt=yes;TrustServerCertificate=no;
```

Observacoes:
- Nao versionar `.env` no Git.
- Para identidade gerenciada, manter variaveis de SPN fora e validar `DefaultAzureCredential` no host.
- `AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS` e recomendado para evitar varrer subscriptions fora do escopo do projeto.

Permissoes exatas para o App Service Principal:

1. Em cada subscription alvo:
   - `Reader`.
2. No SQL Server / banco:
   - permissao de `INSERT/UPDATE/SELECT` em `cost.AzureInventory`.
   - permissao existente para `cost.Focus_Staging`, `cost.IngestionLog` e execucao de `cost.usp_MergeStagingToFact`.
3. No Storage Account de export:
   - `Storage Blob Data Reader` (ou `Storage Blob Data Contributor`, se necessario pelo processo operacional).

## 4. Teste de fumaca antes do agendamento

```powershell
cd C:\Services\FinOpsCollector
.\run_collect.ps1
```

Esperado:
1. Resumo da execucao com `error=0`.
2. Arquivo de log criado em `logs\collect-yyyymmdd-hhmmss.log`.

## 5. Agendamento no Task Scheduler

`deploy/scripts/install-collector-task.ps1` cria a task `AzureFinOps-Collect` com estas opcoes. Manualmente, criar tarefa com:

1. Program/script:
   - `powershell.exe`
2. Arguments:
   - `-NoProfile -ExecutionPolicy Bypass -File "C:\Services\FinOpsCollector\run_collect.ps1"`
3. Start in:
   - `C:\Services\FinOpsCollector`
4. Security options:
   - Run whether user is logged on or not
   - Run with highest privileges (se requerido pela politica)
5. Settings:
   - Stop if runs longer than 2 hours
   - Retry on failure (exemplo: 15 min, 3 tentativas)

## 6. Operacao diaria

1. Verificar ultimo log em `logs\`.
2. Confirmar linha final de resumo:
   - `Coleta finalizada com sucesso (sem erros).`
3. Em caso de falha, localizar bloco:
   - `Erros por blob (N)`

### 6.2 Inventario Azure via Resource Graph

Na mesma execucao, o coletor sincroniza a tabela `cost.AzureInventory`.

Se a coleta do inventario falhar, o erro e registrado, mas a carga FOCUS ja
realizada continua valida. Isso preserva a disponibilidade do dashboard de
custos enquanto a fonte de inventario e reprocessada.

### 6.1 Regra de overwrite (MonthToDate)

Para exports FOCUS com `OverwritePreviousReport`, o banco mantem apenas o
snapshot corrente por `SubscriptionId + BillingPeriod`.

Isso evita dupla contagem quando o mesmo mes e publicado novamente em run mais
novo.

## 7. Modo diagnostico (somente troubleshooting)

Para detalhar HTTP do SDK Azure:

```powershell
$env:AZURE_SDK_VERBOSE = "1"
.\run_collect.ps1
```

Depois, remover para voltar ao modo limpo:

```powershell
Remove-Item Env:AZURE_SDK_VERBOSE
```

## 8. Checklist de go-live da coleta

1. `.venv` criada e dependencias instaladas.
2. `.env` preenchido e validado.
3. `run_collect.ps1` executando manualmente com sucesso.
4. Task Scheduler criado e testado por execucao manual da task.
5. Log e SQL validados no dia seguinte ao primeiro agendamento.

## 9. Runbook de reprocessamento controlado

Use quando for necessario refazer o run mais recente (correcao de regra,
falha parcial, ajuste operacional).

1. Marcar blobs alvo como reprocessaveis em `cost.IngestionLog`:

```sql
UPDATE cost.IngestionLog
SET Status = 'ERROR',
    ErrorMessage = 'Manual reprocess',
    FinishedAtUtc = SYSUTCDATETIME()
WHERE BlobPath IN (<lista de blobs alvo>);
```

2. Executar coleta:

```powershell
.\run_collect.ps1
```

3. Validar que o resumo terminou com `error=0`.
4. Validar no SQL que nao houve dupla contagem no `BillingPeriod` processado.

## 10. Modulo Custo por VM

Ver o desenho em `Docs/Plano_Dashboard_Custo_por_VM.md` e as regras em
`Docs/Metodologia_Custo_por_VM.md`.

### 10.1 Ordem de implantacao

1. Aplicar a migration `AddVmCostAllocation` no banco (colunas novas anulaveis,
   tabelas novas, procedure e view). Os dashboards existentes nao mudam.
2. Conceder os GRANTs do modulo ao usuario do coletor (secao 10.4).
3. Publicar o coletor novo (`collect_azure_costs.py` + `vm_cost_allocation.py`).
   O coletor novo grava colunas que so existem depois da migration: nao inverter
   a ordem.
4. Executar a recarga de ago-nov/2026 (secao 10.3).

### 10.2 O que roda a cada execucao

Depois da coleta FOCUS, do inventario, do retail pricing e dos commitments:

1. **Snapshot de inventario de VM** (Resource Graph) para a data de hoje
   (`cost.VmInventorySnapshot`, `cost.VmResourceRelation`, `cost.VmBackupItem`).
   Reexecutar no mesmo dia substitui o snapshot do dia.
2. **Alocacao** dos meses consolidados ainda nao calculados, ou com carga nova
   depois do ultimo calculo. Um mes e consolidado quando:
   - hoje >= dia `VM_COST_CLOSE_DAY` (padrao 6) do mes seguinte;
   - para cada export de `VM_COST_EXPORTS`, o run mais recente esta completo,
     cobre ate o ultimo dia do mes e foi gerado depois do fim do mes;
   - a `CostFact` do mes contem exatamente esses runs.

Resultados: `cost.VmCostPeriodSummary` com `Status = 'Published'` (aparece no
dashboard) ou `'Inconsistent'` (nao aparece; motivo em `StatusMessage`).
Falhas do modulo aparecem como `vmCostError` no resumo e a task termina com
exit code 2, sem invalidar a carga FOCUS.

Variaveis: `VM_COST_ENABLED`, `VM_COST_SUBSCRIPTIONS`, `VM_COST_DR_SUBSCRIPTION`,
`VM_COST_EXPORTS`, `VM_COST_CLOSE_DAY` (ver `env.example`).

Recalcular um mes consolidado (nao executa a coleta):

```powershell
.\.venv\Scripts\python.exe .\collect_azure_costs.py --recompute 202611
```

Consultar a situacao dos meses:

```sql
SELECT BillingPeriod, Status, TotalBilled, Allocated, Unallocated, Difference,
       InventoryCoverage, ComputedAtUtc, StatusMessage
FROM cost.VmCostPeriodSummary
ORDER BY BillingPeriod DESC;
```

### 10.3 Recarga para preencher as colunas novas (ago-nov/2026)

As linhas carregadas antes do modulo nao tem `ConsumedQuantity`, `SkuMeter` e
`SkuMeterCategory`. Enquanto isso, o mes fica `Inconsistent` com a mensagem
"blob(s) da CostFact carregados sem ConsumedQuantity/SkuMeter".

O runbook da secao 9 **nao basta**: reprocessar o mesmo run nao apaga as linhas
existentes (o DELETE de overwrite so remove runs anteriores) e o MERGE nao
atualiza linhas com o mesmo `RowHash`. Por isso as linhas daqueles blobs sao
apagadas antes. A recarga regrava as mesmas linhas com os mesmos valores: os
dashboards existentes nao mudam. Executar fora do horario de uso, um mes por vez.

1. Guardar os totais do mes antes da recarga:

```sql
SELECT SubscriptionName, COUNT(*) AS Linhas,
       SUM(BilledCost) AS Billed, SUM(EffectiveCost) AS Effective
INTO #antes
FROM cost.CostFact
WHERE BillingPeriod = '202611'
GROUP BY SubscriptionName;
```

2. Apagar as linhas e liberar os blobs para reprocessamento (uma transacao):

```sql
BEGIN TRAN;

SELECT DISTINCT SourceBlobPath INTO #blobs
FROM cost.CostFact WHERE BillingPeriod = '202611';

DELETE cf FROM cost.CostFact cf
INNER JOIN #blobs b ON b.SourceBlobPath = cf.SourceBlobPath;

UPDATE il SET Status = 'ERROR', ErrorMessage = 'Recarga Custo por VM',
              FinishedAtUtc = SYSUTCDATETIME()
FROM cost.IngestionLog il
INNER JOIN #blobs b ON b.SourceBlobPath = il.BlobPath;

COMMIT;
```

3. Executar a coleta: `.\run_collect.ps1`. Conferir `error=0` no resumo.
4. Conferir que nada mudou nos totais (o resultado tem que ser vazio):

```sql
SELECT a.SubscriptionName, a.Linhas, d.Linhas, a.Billed, d.Billed, a.Effective, d.Effective
FROM #antes a
FULL JOIN (
    SELECT SubscriptionName, COUNT(*) AS Linhas,
           SUM(BilledCost) AS Billed, SUM(EffectiveCost) AS Effective
    FROM cost.CostFact WHERE BillingPeriod = '202611' GROUP BY SubscriptionName
) d ON d.SubscriptionName = a.SubscriptionName
WHERE a.Linhas IS NULL OR d.Linhas IS NULL
   OR a.Linhas <> d.Linhas OR a.Billed <> d.Billed OR a.Effective <> d.Effective;
```

5. Se o mes ja passou da data de corte, a mesma execucao calcula a alocacao.
   Conferir `cost.VmCostPeriodSummary` (secao 10.2).

Se algum blob do run nao existir mais no storage, o passo 3 falha para ele:
nao seguir para o proximo mes ate resolver.

### 10.4 Permissoes

- Azure: `Reader` nas subscriptions de `VM_COST_SUBSCRIPTIONS` (Resource Graph
  `resources` e `recoveryservicesresources`). Ja coberto pelo Reader atual.
- SQL (usuario do coletor):

```sql
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO [<usuario do coletor>];
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO [<usuario do coletor>];
GRANT INSERT, DELETE ON cost.VmBackupItem        TO [<usuario do coletor>];
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO [<usuario do coletor>];
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO [<usuario do coletor>];
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO [<usuario do coletor>];
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO [<usuario do coletor>];
-- UPDATE em IngestionLog (colunas novas) e DELETE em CostFact (recarga, secao 10.3)
-- a recarga e executada por um DBA, nao pelo usuario do coletor.
```

### 10.5 Testes

```powershell
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
.\.venv\Scripts\python.exe -m pytest tests -q
```

O teste de paridade (`tests/test_parity_vminventory.py`) compara o resultado com
o `build_vm_cost_report.py` do VMInventory usando os exports locais. Ele e
ignorado quando a pasta do VMInventory nao existe. Variaveis:
`VMINVENTORY_ROOT`, `VM_PARITY_MONTH` (padrao 2026-11) e
`VM_PARITY_INVENTORY_DIR`.
