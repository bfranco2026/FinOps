# Modulo 1 - Coleta em Producao

Este guia cobre somente a operacao de coleta (Blob -> SQL) em ambiente de producao.

> **Instalacao e atualizacao:** [deploy/DEPLOY.md](../../deploy/DEPLOY.md) (secoes 1 a 3 e 8) e
> [deploy/UPDATE.md](../../deploy/UPDATE.md) (secao 3). Os scripts `deploy/scripts/install-collector-task.ps1`
> e `deploy-collector.ps1` preparam a `.venv` e a task `AzureFinOps-Collect`.

## 1. Modelo de seguranca

- A task roda como a gMSA `SWMINTL\_svc_finops$` (sem senha), em `C:\Services\FinOpsCollector`.
- O SQL e acessado com `Trusted_Connection=yes` pela gMSA (sem login SQL).
- A identidade do app registration (TenantId, ClientId, ClientSecret) fica **so** no Key Vault `swm-kv-infra01`,
  nos segredos `FinOps--Azure--*`, lidos com a managed identity do Azure Arc (`azure_auth.py`).
- Em producao (`FINOPS_ENVIRONMENT=Production`) o coletor **aborta com exit code 4** se encontrar
  `AZURE_TENANT_ID`, `AZURE_CLIENT_ID` ou `AZURE_CLIENT_SECRET` no `.env`/ambiente, senha na
  `SQL_CONNECTION_STRING`, ou `FINOPS_KEYVAULT_URI` ausente, ou se nao conseguir ler os tres segredos.
- Desenvolvimento (PC): sem `FINOPS_KEYVAULT_URI` e com `FINOPS_ENVIRONMENT=Development`, usa
  `DefaultAzureCredential` (`az login`).

## 2. Pre-requisitos e permissoes

Ver [DEPLOY.md](../../deploy/DEPLOY.md): Python para todos os usuarios e ODBC 18 (secao 5), GRANTs da gMSA
(secao 2.2), Key Vault (secao 3) e roles do app registration na Azure (secao 8.3).

## 3. Configurar variaveis de ambiente

Criar o `.env` a partir de `env.example` (ja no modelo de producao) e preencher storage e subscriptions
([DEPLOY.md, secao 8.2](../../deploy/DEPLOY.md)). O `.env` nao tem segredos, mas nao o versione.

## 4. Teste de fumaca

Rode **pela task**, para usar a gMSA (rodar `run_collect.ps1` com a sua conta usa as suas permissoes no SQL):

```powershell
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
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
2. Conceder os GRANTs do modulo a gMSA (secao 10.4; ja incluidos em DEPLOY.md 2.2).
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

> Na implantacao da versao 2 esta recarga e feita para os quatro meses de uma vez, em
> [deploy/UPDATE.md, secao 0, passos B4 a B6](../../deploy/UPDATE.md). O procedimento abaixo, mes a mes,
> serve para repetir a recarga depois.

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

3. Executar a coleta pela task: `Start-ScheduledTask -TaskName 'AzureFinOps-Collect'`. Conferir `error=0` no resumo.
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
- SQL (gMSA `SWMINTL\_svc_finops$`; ja incluido em DEPLOY.md 2.2):

```sql
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmBackupItem        TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO [SWMINTL\_svc_finops$];
-- UPDATE em IngestionLog (colunas novas) e DELETE em CostFact (recarga, secao 10.3)
-- a recarga e executada por um DBA, nao pela gMSA.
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
