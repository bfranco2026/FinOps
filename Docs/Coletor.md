# Coletor

Script Python em `Data/AzureFinOps.Collect-Modulo1`, executado uma vez por dia pela task `AzureFinOps-Collect` no
`pir-app-iis01`, como a gMSA. Instalação e atualização: [deploy/DEPLOY.md](../deploy/DEPLOY.md) §8 e
[deploy/UPDATE.md](../deploy/UPDATE.md) §4.

| Arquivo | Função |
|---|---|
| `collect_azure_costs.py` | Execução completa (etapas abaixo) |
| `vm_cost_allocation.py` | Cálculo do Custo por VM ([metodologia](Metodologia_Custo_por_VM.md)) |
| `azure_auth.py` | Credencial Azure: Key Vault em produção, `az login` em desenvolvimento |
| `run_collect.ps1` | Chamado pela task: roda o coletor com a `.venv` e grava `logs\collect-<data>.log` |
| `env.example` | Modelo do `.env` (sem segredos) |
| `requirements.txt`, `requirements-dev.txt` | Dependências; a segunda inclui o pytest |

## O que roda a cada execução

1. **Custos FOCUS:** lista os `manifest.json` em `AZURE_EXPORT_DIRECTORY` (do mais antigo para o mais novo). Para cada
   part ainda não carregado (`IngestionLog`), baixa, normaliza, grava no `Focus_Staging` e chama a
   `usp_MergeStagingToFact` ([regra MonthToDate](Banco.md#carga-regra-monthtodate)).
2. **Inventário** (Resource Graph) → `AzureInventory`.
3. **Preços de varejo** de VM → `AzureRetailPrice`.
4. **Reservas e Savings Plans** → `AzureCommitment`.
5. **Snapshot de VM** do dia → `VmInventorySnapshot`, `VmResourceRelation`, `VmBackupItem`. Rodar de novo no mesmo dia
   substitui o snapshot do dia.
6. **Custo por VM** dos meses consolidados que ainda não foram calculados ou que receberam carga nova.

Cada etapa é independente: uma falha é registrada e as outras seguem. O log termina com `Resumo da execucao` e um bloco
`Erros na execucao` quando houver erro.

| Exit code | Significado |
|---|---|
| 0 | Sucesso |
| 1 | Falha inesperada (exceção no log) |
| 2 | Terminou com erros em alguma etapa (ver o bloco `Erros na execucao`) |
| 4 | Configuração de produção inválida: segredo no `.env`, senha na connection string, `FINOPS_KEYVAULT_URI` ausente ou falha ao ler o Key Vault. Nada é executado |

## Variáveis (`.env`)

| Variável | Uso |
|---|---|
| `AZURE_STORAGE_ACCOUNT_URL`, `AZURE_EXPORT_CONTAINER`, `AZURE_EXPORT_DIRECTORY` | Onde estão os exports. Um subdiretório (ex.: `exports/devtest-focus-cost`) processa só aquele export |
| `AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS`, `AZURE_RESOURCE_GRAPH_SCOPE`, `RESOURCE_GRAPH_BATCH_SIZE` | Inventário |
| `FINOPS_KEYVAULT_URI`, `FINOPS_ENVIRONMENT` | Produção: vault e `Production`. Desenvolvimento: sem vault e `Development` |
| `SQL_CONNECTION_STRING` | ODBC 18; em produção `Trusted_Connection=yes` |
| `RETAIL_PRICES_*`, `COMMITMENTS_ENABLED`, `RESERVATIONS_API_VERSION`, `SAVINGS_PLANS_API_VERSION`, `BATCH_SIZE` | Têm padrão no `env.example` |
| `VM_COST_ENABLED`, `VM_COST_SUBSCRIPTIONS`, `VM_COST_DR_SUBSCRIPTION`, `VM_COST_EXPORTS`, `VM_COST_CLOSE_DAY` | Custo por VM; têm padrão no `env.example` |
| `AZURE_SDK_VERBOSE=1` | Diagnóstico: log detalhado de HTTP do SDK Azure |

## Rodar no PC (desenvolvimento)

```powershell
cd Data\AzureFinOps.Collect-Modulo1
py -3 -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
Copy-Item env.example .env      # apague FINOPS_KEYVAULT_URI, use FINOPS_ENVIRONMENT=Development e um banco de teste
az login
.\run_collect.ps1
```

Nunca aponte o PC para o Key Vault ou o banco de produção.

## Operação

**Rodar agora em produção:** sempre pela task, que usa a gMSA. O `run_collect.ps1` rodado à mão usa a sua conta.

```powershell
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
Get-ChildItem C:\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Wait
```

**Recalcular o Custo por VM de um mês** (não executa a coleta):

```powershell
.\.venv\Scripts\python.exe .\collect_azure_costs.py --recompute 202611
```

**Situação dos meses do Custo por VM:**

```sql
SELECT BillingPeriod, Status, TotalBilled, Allocated, Unallocated, Difference, InventoryCoverage, StatusMessage
FROM cost.VmCostPeriodSummary ORDER BY BillingPeriod DESC;
```

`Published` aparece no dashboard; `Inconsistent` não aparece, e o motivo está em `StatusMessage`. Meses anteriores a
08/2026 ficam como não consolidados: foram carregados antes do Custo por VM.

### Reprocessar blobs

Para carregar de novo um blob com erro ou depois de uma correção, marque-o como `ERROR` e rode a task:

```sql
UPDATE cost.IngestionLog SET Status = 'ERROR', ErrorMessage = 'Reprocessamento manual', FinishedAtUtc = SYSUTCDATETIME()
WHERE BlobPath IN (<blobs>);
```

Isso **não** regrava linhas que já estão na `CostFact` (o merge não atualiza o mesmo `RowHash`). Para isso, use a
recarga abaixo.

### Recarregar um mês

Usado quando uma coluna nova precisa ser preenchida em linhas já carregadas. A recarga regrava as mesmas linhas com os
mesmos valores. Faça fora do horário, um mês por vez, com um login db_owner:

```sql
-- 1. Totais de antes
SELECT SubscriptionName, COUNT(*) AS Linhas, SUM(BilledCost) AS Billed, SUM(EffectiveCost) AS Effective
INTO dbo.Recarga_Antes FROM cost.CostFact WHERE BillingPeriod = '202611' GROUP BY SubscriptionName;

-- 2. Apagar as linhas e liberar os blobs
BEGIN TRAN;
SELECT DISTINCT SourceBlobPath INTO #blobs FROM cost.CostFact WHERE BillingPeriod = '202611';
DELETE cf FROM cost.CostFact cf INNER JOIN #blobs b ON b.SourceBlobPath = cf.SourceBlobPath;
UPDATE il SET Status = 'ERROR', ErrorMessage = 'Recarga', FinishedAtUtc = SYSUTCDATETIME()
FROM cost.IngestionLog il INNER JOIN #blobs b ON b.SourceBlobPath = il.BlobPath;
COMMIT;
```

3. Rode a task e confira que todos os blobs ficaram `done`.
4. Compare os totais. O resultado tem que ser **vazio**; depois, `DROP TABLE dbo.Recarga_Antes`:

```sql
SELECT a.SubscriptionName, a.Linhas, d.Linhas, a.Billed, d.Billed
FROM dbo.Recarga_Antes a
FULL JOIN (SELECT SubscriptionName, COUNT(*) AS Linhas, SUM(BilledCost) AS Billed, SUM(EffectiveCost) AS Effective
           FROM cost.CostFact WHERE BillingPeriod = '202611' GROUP BY SubscriptionName) d
  ON d.SubscriptionName = a.SubscriptionName
WHERE a.Linhas IS NULL OR d.Linhas IS NULL OR a.Linhas <> d.Linhas OR a.Billed <> d.Billed OR a.Effective <> d.Effective;
```

Se um blob do mês não existir mais no storage, a recarga falha para ele: não siga para o próximo mês sem resolver.

## Erros no log

| Mensagem | O que fazer |
|---|---|
| `EXECUTE permission was denied` / `permission denied` | GRANT faltando para a gMSA ([DEPLOY.md §2.2](../deploy/DEPLOY.md#22-acesso-da-gmsa)); rode a task de novo |
| `Falha na coleta de retail pricing: HTTP Error 429` | Limite da API de preços; a próxima execução tenta de novo |
| `Savings Plans nao coletados ... (403)` | App registration sem leitura de Savings Plans; as reservas seguem normais |
| `Custo por VM 2026xx: mes nao consolidado` | Esperado antes de 08/2026 e antes do dia 6 do mês seguinte |
| `Configuracao de producao invalida` (exit 4) | Corrigir o `.env`; a mensagem diz o quê |
| Outros | [DEPLOY.md §12](../deploy/DEPLOY.md#12-solução-de-problemas) |

## Testes

```powershell
.venv\Scripts\python.exe -m pytest tests -q
```

`tests/test_parity_vminventory.py` compara o Custo por VM com o `build_vm_cost_report.py` do VMInventory usando
exports locais; é ignorado quando a pasta do VMInventory não existe (`VMINVENTORY_ROOT`, `VM_PARITY_MONTH`).

Testes manuais úteis depois de mudar o coletor: rodar duas vezes seguidas (a segunda só deve ter `skipped`), rodar
com `AZURE_EXPORT_DIRECTORY` apontando para um único export, e conferir a consulta de blobs por mês em
[Banco.md](Banco.md#consultas-úteis).
