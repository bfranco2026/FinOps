# 🧪 Plano de Testes — Fase 1 (Módulo 0 + Módulo 1)

> Status: ✅ Finalizado (rodada consolidada de validação concluída).

> Escopo: validar a **fundação de dados** (SQL Server + EF Core) e a **ingestão**
> (`collect_azure_costs.py`) ponta a ponta, incluindo o **primeiro export real**
> lido diretamente do Blob Storage (sem mocks).
> Pré-requisito de leitura: [Implemntação_por_modulos.md](Implemntação_por_modulos.md) — Módulos 0 e 1.
>
> Continuidade: validações do Módulo 4 (classificação por categoria e endpoints dedicados)
> estão consolidadas em [TestPlan_phase2.md](TestPlan_phase2.md).

---

## 0. Contexto e correções já aplicadas nesta rodada

Antes deste teste, foram corrigidos no código (ver commits/alterações locais):

1. **Gzip**: os exports reais da Azure (`compressionMode: Gzip`) vêm como
   `.csv.gz`. O parser agora descompacta antes de `pd.read_csv`
   (`parse_export_bytes` em `collect_azure_costs.py`).
2. **BillingPeriod**: extraído de `manifest.runInfo.startDate` (com fallback
   para o path `.../20260801-20260831/...`), já que o manifest real não tem
   campo `billingPeriod`/`dateRange` no nível raiz.
3. **`ProviderName` e `CommitmentDiscountCategory`**: adicionados em `CostFact`
  (entidade, configuração EF, migration e `usp_MergeStagingToFact`) para
  suportar multi-cloud (Módulo futuro) e Reservas (Módulo 7).
4. **Views/Function/Procedure nunca eram criadas no banco**: a migration
   `InitialCreate` agora chama `migrationBuilder.Sql(SqlResource.Read(...))`
   para os 5 objetos (`fn_ExtractResourceGroup`, `usp_MergeStagingToFact`, e as
   3 views). Sem isso, `EXEC cost.usp_MergeStagingToFact` falharia em qualquer
   ambiente novo.
5. **`CREATE VIEW/PROCEDURE/FUNCTION` dentro do script idempotente**: o
   `dotnet ef migrations script --idempotent` envolve cada `migrationBuilder.Sql()`
   num bloco `IF NOT EXISTS(...) BEGIN...END`, o que viola a regra do T-SQL de
   que `CREATE VIEW/PROCEDURE/FUNCTION` deve ser a **primeira instrução do
   batch** (erro 111). Os 5 arquivos `.sql` agora executam o `CREATE OR ALTER`
   dentro de `EXEC(N'...')` para contornar isso. `schema.sql` foi regenerado.
6. **MonthToDate + OverwritePreviousReport**: o merge foi ajustado para tratar
  cada novo run como snapshot substitutivo do mesmo `SubscriptionId + BillingPeriod`
  (preservando múltiplos parts do mesmo `ManifestRunId`) e evitando soma de
  snapshots antigos do mesmo mês.
7. **Reexecução operacional**: `run_collect.ps1` foi ajustado para não falhar por
  ruído de stderr/logging em PowerShell durante a execução de `python.exe`.

Este plano existe para **provar, com dados reais**, que essas correções
funcionam de ponta a ponta.

---

## 1. Pré-requisitos

### 1.1 Ambiente .NET / EF Core

- .NET 8 SDK instalado (`dotnet --version`).
- Ferramenta `dotnet-ef` instalada (`dotnet tool list --global` deve listar
  `dotnet-ef`; senão: `dotnet tool install --global dotnet-ef`).

### 1.2 SQL Server de teste

- Uma instância SQL Server (local, container Docker ou Azure SQL) **dedicada a
  teste** — não usar produção.
- Uma connection string com permissão para criar schema/tabelas/objetos.

### 1.3 Python (máquina que vai rodar a ingestão)

- Python 3.10+.
  ```powershell
  winget install --id Python.Python.3.10 --scope machine
  py -3.10 --version
  ```
- ODBC Driver 18 for SQL Server instalado no SO.
- Sequência recomendada (ambiente limpo, do zero):
  ```powershell
  cd Data/AzureFinOps.Collect-Modulo1
  # opcional: recriar venv caso exista ou esteja corrompido
  if (Test-Path .venv) { Remove-Item -Recurse -Force .venv }

  py -3.10 -m venv .venv
  .venv\Scripts\Activate.ps1
  python -m pip install --upgrade pip
  pip install pandas pyodbc azure-identity azure-storage-blob pyarrow python-dotenv
  ```
- Se quiser usar `requirements.txt`, execute no mesmo diretório do script (não
  dentro de `.venv/Scripts`):
  ```powershell
  cd Data/AzureFinOps.Collect-Modulo1
  .venv\Scripts\Activate.ps1
  pip install -r requirements.txt
  ```
- Arquivo `.env` criado a partir de `env.example`, preenchido com:
  - Local do arquivo: `Data/AzureFinOps.Collect-Modulo1/.env`
  - `AZURE_STORAGE_ACCOUNT_URL` — conta de storage do export que você vai testar
    primeiro (ver seção 1.4 — **cada subscription pode ter uma storage account
    diferente**, confirme em `deliveryConfig.containerUri` do `manifest.json`).
  - `AZURE_EXPORT_CONTAINER` — normalmente `cost-exports` (confirme o nome real
    do container na Storage Account).
  - `AZURE_EXPORT_DIRECTORY` — o prefixo onde o export grava, ex.:
    `exports/production-focus-cost` (ver `rootFolderPath` + `exportConfig.exportName`
    no `manifest.json` real).
  - Credenciais para `DefaultAzureCredential`: em máquina local, preencha
    `AZURE_TENANT_ID` / `AZURE_CLIENT_ID` / `AZURE_CLIENT_SECRET` de um Service
    Principal com papel **Storage Blob Data Reader** no container; em VM/Function
    do Azure, deixe em branco e use Managed Identity.
  - `SQL_CONNECTION_STRING` apontando para o SQL Server de teste (seção 1.2).

> ⚠️ **Nunca** commitar o `.env` real (já está coberto por `.gitignore`).

### 1.4 Confirmar onde cada export real grava

Os 5 exports já configurados (ver pasta `Exports/` deste repositório, que
contém apenas os `manifest.json`/amostras de cada um) são:

| Export (subscription) | Pasta local de referência |
|---|---|
| devtest-focus-cost | `Exports/devtest-focus-cost/` |
| disasterrecovery-focus-cost | `Exports/disasterrecovery-focus-cost/` |
| infrastructure-focus-cost | `Exports/infrastructure-focus-cost/` |
| production-focus-cost | `Exports/production-focus-cost/` |
| swmintl-focus-cost | `Exports/swmintl-focus-cost/` |

Cada `manifest.json` real tem `deliveryConfig.containerUri` apontando para a
**Storage Account** de destino daquele export — confirme se são a mesma conta
ou contas diferentes por subscription antes de configurar o `.env`. Para o
**primeiro teste**, escolha **uma única subscription** (sugestão: `devtest`,
por ser o ambiente de menor risco) e valide o fluxo completo antes de repetir
para as demais (repetir = trocar `.env` e rodar de novo, uma vez por
subscription/storage account).

Com base nos manifests amostrados neste repositório, os 5 exports atualmente
apontam para a mesma Storage Account (`saprodlogseastus`) e para o mesmo
`rootFolderPath` (`exports`). Na prática:

- `AZURE_STORAGE_ACCOUNT_URL` e `AZURE_EXPORT_CONTAINER` tendem a ficar iguais.
- Para testar de forma determinística uma subscription por vez, ajuste
  `AZURE_EXPORT_DIRECTORY` para cada export:
  - `exports/devtest-focus-cost`
  - `exports/disasterrecovery-focus-cost`
  - `exports/infrastructure-focus-cost`
  - `exports/production-focus-cost`
  - `exports/swmintl-focus-cost`

> Observação: se usar apenas `AZURE_EXPORT_DIRECTORY=exports`, o coletor
> processa todos os manifests encontrados nesse prefixo na mesma execução.
> Use subdiretório específico quando quiser isolar apenas uma subscription.

---

## 2. Etapa A — Deploy do schema no banco de teste

Objetivo: provar que a migration corrigida cria **tabelas + os 5 objetos de
programmability** sem erro.

```powershell
cd Data/AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = "Server=SEU_SQL_TESTE;Database=FinOpsTeste;Trusted_Connection=True;TrustServerCertificate=True;"
dotnet ef database update
```

**Critério de aceite:**
- Comando termina sem erro.
- No banco, existem:
  ```sql
  SELECT name, type_desc FROM sys.objects
  WHERE schema_id = SCHEMA_ID('cost')
    AND type IN ('U','P','V','FN')
  ORDER BY type_desc, name;
  ```
  Deve listar as tabelas (`CostFact`, `Focus_Staging`, `IngestionLog`,
  `__EFMigrationsHistory`), a function `fn_ExtractResourceGroup`, a procedure
  `usp_MergeStagingToFact` e as 3 views (`vw_DailyBySubscription`,
  `vw_CostByApplication`, `vw_ChargebackByCostCenter`).
- `sp_helptext 'cost.usp_MergeStagingToFact'` retorna o corpo esperado (sem
  erro "objeto não encontrado").

**Alternativa (novo ambiente via script exportado):** em vez de
`dotnet ef database update`, execute `Data/AzureFinOps.Data-Modulo0/schema.sql`
diretamente via `sqlcmd`/SSMS/Azure Data Studio contra um banco vazio e repita
a mesma validação acima. Os dois caminhos (migration e script) devem produzir
o mesmo resultado.

---

## 3. Etapa B — Primeira ingestão real (Blob Storage → SQL)

Objetivo: rodar `collect_azure_costs.py` contra o export real de **uma**
subscription e confirmar que os dados chegam corretos em `CostFact`.

```powershell
cd Data/AzureFinOps.Collect-Modulo1
.venv\Scripts\Activate.ps1
python collect_azure_costs.py
```

**Critério de aceite:**
1. Log não mostra `ERROR`; termina com "Coleta finalizada com sucesso.".
2. `cost.IngestionLog` tem uma linha com `Status = 'DONE'`, `BillingPeriod`
   preenchido no formato `AAAAMM` (ex.: `202608`), e `RowsLoaded > 0`:
   ```sql
   SELECT TOP 10 * FROM cost.IngestionLog ORDER BY StartedAtUtc DESC;
   ```
3. `cost.Focus_Staging` foi limpo após o merge (a procedure deleta as linhas
   processadas do staging ao final) — confirma que o merge rodou:
   ```sql
   SELECT COUNT(*) FROM cost.Focus_Staging; -- esperado: 0 (ou só linhas de outro blob em andamento)
   ```
4. `cost.CostFact` tem linhas para o período testado, com `ProviderName`
   preenchido (ex.: `Azure`) e `SubscriptionId`/`SubscriptionName` coerentes
   com a subscription testada:
   ```sql
   SELECT TOP 20 ProviderName, SubscriptionName, ServiceName, BilledCost, EffectiveCost, BillingPeriod
   FROM cost.CostFact
   ORDER BY CostFactId DESC;
   ```
5. Contagem de linhas carregadas confere com `dataRowCount` do `manifest.json`
   correspondente (ex.: `production-focus-cost` → `dataRowCount: 5901`).

---

## 4. Etapa C — Teste de idempotência (reprocessamento)

Objetivo: confirmar que rodar a ingestão de novo **não duplica** dados.

```powershell
python collect_azure_costs.py
```

**Critério de aceite:**
- Log mostra `Ignorando (ja ingerido): <blob>` para o(s) part(s) já
  processado(s) (via `blob_already_ingested`).
- `SELECT COUNT(*) FROM cost.CostFact` não muda em relação ao final da Etapa B.
- Nenhuma nova linha em `IngestionLog` para o mesmo `BlobPath` com `Status='DONE'`
  duplicado (deve haver só uma linha `DONE` por blob).

> Teste complementar: force uma nova execução do export (ou aguarde a próxima
> execução agendada) e rode o script de novo — deve processar **apenas** o(s)
> blob(s) novo(s), mantendo os antigos intactos (dedupe adicional via `RowHash`
> na `MERGE`, mesmo que o `IngestionLog` seja perdido/resetado).

---

## 5. Etapa D — Reconciliação (banco x portal)

Objetivo: confirmar que o valor agregado bate com o Azure Portal.

1. No [Azure Portal → Cost Management → Cost analysis](https://portal.azure.com),
   filtre pela subscription testada e pelo mesmo período (`ChargePeriodStart`
   coberto pelo export, ex.: 2026-08-01 a 2026-08-11 conforme `runInfo`).
2. Compare o **Actual cost** total do portal com:
   ```sql
   SELECT SUM(BilledCost) AS TotalBilledCost, BillingCurrency
   FROM cost.vw_DailyBySubscription
   WHERE SubscriptionName = 'NOME_DA_SUBSCRIPTION'
   GROUP BY BillingCurrency;
   ```
3. **Critério de aceite:** diferença dentro de uma margem pequena (ex.: < 1%),
   atribuível a arredondamento ou a dados ainda não fechados no portal
   (o export é `MonthToDate`, então pode haver diferença se o portal já
   fechou o mês e o export não foi re-executado).

---

## 6. Etapa E — Validação das views de negócio

```sql
SELECT TOP 20 * FROM cost.vw_DailyBySubscription ORDER BY UsageDate DESC;
SELECT TOP 20 * FROM cost.vw_CostByApplication ORDER BY BilledCost DESC;
SELECT TOP 20 * FROM cost.vw_ChargebackByCostCenter ORDER BY BillingPeriod DESC;
```

**Critério de aceite:**
- As 3 consultas executam sem erro e retornam linhas (desde que os recursos
  tenham as tags `Application`/`CostCenter` — se vierem vazias, é sinal de que
  a **padronização de tags** (pré-requisito do Módulo 0) ainda não está em
  vigor nesses recursos, não um bug do pipeline).

---

## 7. Etapa F — Teste de erro / rollback

Objetivo: confirmar que uma falha no meio da ingestão não deixa dado
inconsistente.

**Simulação sugerida:** renomeie temporariamente a procedure
(`EXEC sp_rename 'cost.usp_MergeStagingToFact', 'usp_MergeStagingToFact_tmp';`)
em um banco de teste descartável, rode o script contra um blob ainda não
ingerido, e observe o comportamento; depois desfaça o rename.

**Critério de aceite:**
- O script captura a exceção (`except Exception as ex`), executa `conn.rollback()`
  e grava em `IngestionLog` uma linha com `Status = 'ERROR'` e `ErrorMessage`
  preenchido com o texto do erro.
- `cost.Focus_Staging` **não** fica com linhas órfãs do blob que falhou (o
  `rollback()` desfaz o `INSERT` do staging feito antes do erro no merge).
- Rodar o script novamente (após desfazer a simulação) reprocessa esse mesmo
  blob com sucesso, já que `Status != 'DONE'` não bloqueia nova tentativa.

---

## 8. Repetir para as demais subscriptions

Depois que as etapas A–F passarem para a primeira subscription, você tem duas
estratégias válidas:

1. Executar uma única vez com `AZURE_EXPORT_DIRECTORY=exports` para processar
  todas as subscriptions na mesma rodada.
2. Executar separado por subscription, trocando `AZURE_EXPORT_DIRECTORY` para
  cada subdiretório (`exports/devtest-focus-cost`, etc.), quando quiser maior
  controle por ambiente.

No cenário atual dos manifests amostrados, normalmente `AZURE_STORAGE_ACCOUNT_URL`
e `AZURE_EXPORT_CONTAINER` permanecem iguais.

---

## 9. Checklist final da Fase 1

- [x] Etapa A: schema (migration **e** `schema.sql`) validado em banco de teste.
- [x] Etapa B: ingestão real de pelo menos 1 subscription concluída com sucesso.
- [x] Etapa C: idempotência confirmada (reprocessamento sem duplicar).
- [x] Etapa D: reconciliação banco x portal dentro da margem aceitável.
- [x] Etapa E: as 3 views retornam dados coerentes.
- [x] Etapa F: cenário de erro tratado corretamente (rollback + log).
- [x] Etapas B–E repetidas para as 5 subscriptions.

### Evidências consolidadas (rodada 2026-08-12)

- Etapa A: `dotnet ef database update` executado com sucesso; procedure validada por `OBJECT_DEFINITION`.
- Etapa B/C: coleta em `exports` concluída com `error=0`; reprocessamento sem erro de chave duplicada.
- Etapa D: para `Dev/Test` em 2026-08-01..2026-08-11, Portal `USD 299.89` vs SQL `USD 298.0899969992` (diferença ~0.60%, dentro da margem de 1%).
- Etapa E: as 3 views executam sem erro; `vw_ChargebackByCostCenter` depende da presença de tags `CostCenter` para retornar linhas.
- Etapas B–E (5 subscriptions): rodada completa executada após correção de overwrite, com snapshots consolidados por `BillingPeriod`.

Com todos os itens acima marcados, a **Fase 1 (Módulo 0 + Módulo 1)** está
formalmente concluída. Com os Módulos 2 e 3 já finalizados na sequência, o
projeto avança para o **Módulo 4 (Dashboard Recursos por Categoria)**, conforme o roadmap em
[Implemntação_por_modulos.md](Implemntação_por_modulos.md).
