# Sistema de Controle de Custos Azure — Procedimento de Implementação

> Guia operacional para coletar dados de custo da Azure em formato FOCUS,
> armazenar em Storage Account e ingerir em SQL Server.
> Autor: apoio para Bruno Franco — IT Specialist (SWM Brasil)

---

## Visão geral da arquitetura

```text
Azure Cost Management
        |
        v
Export FOCUS (CSV ou Parquet) --> Storage Account (container)
                                        |
                                        v
                            collect_azure_costs.py
                            (Azure Function Timer / VM)
                                        |
                                        v
                                   SQL Server
                              (staging -> fato -> views)
                                        |
                        +---------------+---------------+
                        v               v               v
                   API .NET 8       React/Angular     Power BI
```

---

## Componentes entregues

| Arquivo | Função |
|---------|--------|
| `../AzureFinOps.Data-Modulo0/schema.sql` | Script idempotente exportado das migrations EF Core para criar schema/tabelas/objetos |
| `collect_azure_costs.py` | Script de coleta: lê manifest, baixa parts, normaliza e carrega no SQL |
| `requirements.txt` | Dependências Python |
| `env.example` | Modelo de variáveis de ambiente |

## Extensao para Azure Hybrid Benefit

O coletor agora também consulta o Azure Resource Graph e sincroniza o inventario
em `cost.AzureInventory`. Esse dataset alimenta o dashboard dedicado de AHB do
Módulo 5.

Pipeline adicional:

```text
Azure Resource Graph -> collect_azure_costs.py -> cost.AzureInventory
```

Permissoes adicionais da identidade:

- `Reader` nas subscriptions alvo.
- Permissao de Resource Graph para leitura do inventario.
- Escrita no SQL Server para atualizar `cost.AzureInventory`.

---

## Detalhamento do Schema SQL

- **`cost.Focus_Staging`** — carga bruta do export. Todas as colunas como texto
  para tolerar variações de versão FOCUS e problemas de locale/decimal.
- **`cost.CostFact`** — tabela fato tipada (`DECIMAL(38,10)`), com `BilledCost` e
  `EffectiveCost` separados, tags mais usadas já extraídas em colunas
  (`Tag_Application`, `Tag_CostCenter`, `Tag_Owner`, `Tag_Environment`).
- **`cost.fn_ExtractResourceGroup`** — extrai o Resource Group do `ResourceId`.
- **`cost.usp_MergeStagingToFact`** — MERGE idempotente (via `RowHash` SHA-256),
  com `TRY_CONVERT` seguro para tipos e regra de **overwrite por snapshot**
  para exports `MonthToDate` (`SubscriptionId + BillingPeriod`).
- **Views prontas**:
  - `cost.vw_DailyBySubscription` — custo diário por assinatura.
  - `cost.vw_CostByApplication` — custo consolidado por aplicação (VM + OS + disco + rede via tag).
  - `cost.vw_ChargebackByCostCenter` — showback/chargeback por centro de custo.

---

## Detalhamento do Script Python

O script segue o fluxo recomendado pela Microsoft (export → storage → ingestão),
usando o `manifest.json` para processar todos os *parts* na ordem correta:

1. Lista todos os `manifest.json` dentro de `AZURE_EXPORT_DIRECTORY`.
2. Processa os manifests em ordem de data (mais antigo para mais novo).
3. Para cada manifest, baixa os parts (CSV ou Parquet).
4. Normaliza colunas (aliases para variações de versão FOCUS).
5. `BULK INSERT` no staging com `fast_executemany`.
6. Chama a procedure de merge (staging → fato).
7. Registra em `cost.IngestionLog` (idempotente — não reprocessa arquivo já carregado).
8. Consulta o Azure Resource Graph e grava o inventario em `cost.AzureInventory`.

### Regra de snapshot (importante)

Os exports FOCUS deste projeto usam `timeFrame=MonthToDate` com
`dataOverwriteBehavior=OverwritePreviousReport`.

Na prática:
1. um novo run do mesmo mês substitui o snapshot anterior;
2. o merge remove runs antigos do mesmo `SubscriptionId + BillingPeriod`;
3. parts do mesmo `ManifestRunId` são preservados durante a carga;
4. meses diferentes coexistem normalmente (ex.: agosto e setembro).

Autenticação via `DefaultAzureCredential`, permitindo uso de **Managed Identity**
quando executado dentro de uma Azure Function ou VM (sem segredos no código).

---

## Ordem de execução (passo a passo)

### 1) Preparar banco

- Opção A (recomendada): aplicar migration EF Core no projeto
  `Data/AzureFinOps.Data-Modulo0`.
- Opção B: executar `Data/AzureFinOps.Data-Modulo0/schema.sql` em banco vazio.

#### Banco do zero (roteiro validado)

1. Gerar schema idempotente atualizado a partir das migrations:

```powershell
cd Data/AzureFinOps.Data-Modulo0
dotnet build
dotnet ef migrations script --idempotent --output ./schema.sql --project . --startup-project .
```

2. Criar banco vazio e aplicar `schema.sql` (SSMS/Azure Data Studio).
3. Validar que a migration inicial foi registrada:

```sql
SELECT MigrationId
FROM cost.__EFMigrationsHistory
ORDER BY MigrationId;
```

4. Se optar por pipeline 100% EF no ambiente alvo, execute:

```powershell
cd Data/AzureFinOps.Data-Modulo0
dotnet ef database update
```

> Regra prática: use **um** método por ambiente (script idempotente **ou** `database update`) para evitar drift operacional.

### 2) Preparar Python (Windows / PowerShell)

```powershell
cd Data/AzureFinOps.Collect-Modulo1

# opcional: recriar venv do zero
if (Test-Path .venv) { Remove-Item -Recurse -Force .venv }

py -3.10 -m venv .venv
.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip

# instalacao minima para o fluxo atual (Blob -> SQL)
pip install pandas pyodbc azure-identity azure-storage-blob pyarrow python-dotenv
```

> Importante: rode os comandos no diretório `Data/AzureFinOps.Collect-Modulo1`.
> Se você estiver em `.venv/Scripts`, o `pip install -r requirements.txt` falha
> com "No such file or directory" porque o arquivo não está nesse caminho.

### 3) Configurar variáveis

- Crie `Data/AzureFinOps.Collect-Modulo1/.env` a partir de `env.example`.
- Preencha: `AZURE_STORAGE_ACCOUNT_URL`, `AZURE_EXPORT_CONTAINER`,
  `AZURE_EXPORT_DIRECTORY`, `AZURE_RESOURCE_GRAPH_SCOPE`,
  `AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS`, `RESOURCE_GRAPH_BATCH_SIZE`,
  `SQL_CONNECTION_STRING`.
- **Desenvolvimento (PC):** apague `FINOPS_KEYVAULT_URI`, use `FINOPS_ENVIRONMENT=Development` e faça
  `az login`: o coletor usa `DefaultAzureCredential`. Nunca aponte o PC para o vault de produção.
- **Produção:** nenhum segredo no `.env`. A identidade do app vem do Key Vault (`FINOPS_KEYVAULT_URI`) e o SQL usa
  `Trusted_Connection=yes` (gMSA). Ver `PRODUCAO_COLETA.md`, seção 1, e `deploy/DEPLOY.md`.

### 4) Executar coleta

```powershell
cd Data/AzureFinOps.Collect-Modulo1
.venv\Scripts\Activate.ps1
python collect_azure_costs.py
```

### Logs operacionais (leitura rápida)

- O coletor agora reduz o ruído do SDK Azure por padrão.
- Em caso de falha, o fim da execução traz um bloco curto `Erros por blob (N)` com:
  - caminho do blob
  - tipo da exceção
  - mensagem objetiva
- Para diagnóstico profundo de HTTP/auth do SDK, habilite:

```powershell
$env:AZURE_SDK_VERBOSE = "1"
python collect_azure_costs.py
```

### 5) Repetir por subscription

- Se `AZURE_EXPORT_DIRECTORY=exports`, uma única execução já processa todos os
  manifests das subscriptions que estiverem sob esse prefixo.
- Se quiser processar apenas uma subscription, use o subdiretório específico
  (ex.: `exports/devtest-focus-cost`).

### Pré-requisitos de permissão
- **Cost Management Contributor** ou **Owner** no escopo do export
  (subscription, resource group ou billing account).
- **Storage Blob Data Contributor** na Storage Account (para a identidade do
  serviço de export e para a identidade que roda o coletor).
- ODBC Driver 18 for SQL Server instalado no host do coletor.

---

## Módulo Custo por VM

A cada execução, depois da carga FOCUS, o coletor grava um snapshot do inventário de VM (Resource Graph) e calcula o custo por VM dos **meses consolidados** (`vm_cost_allocation.py`). O resultado alimenta o dashboard VM Cost e os CSVs `Cost_per_VM_<yyyy-MM>.csv` e `VM_Cost_Summary_<yyyy-MM>.csv`.

- Regras: [Docs/Metodologia_Custo_por_VM.md](../../Docs/Metodologia_Custo_por_VM.md)
- Operação, variáveis `VM_COST_*`, recarga e permissões: [PRODUCAO_COLETA.md, seção 10](PRODUCAO_COLETA.md)
- Recalcular um mês: `python collect_azure_costs.py --recompute 202611`
- Testes: `pip install -r requirements-dev.txt` e `pytest tests -q`

## Consultas úteis

### Custo total consolidado de uma VM (compute + OS + disco + rede via tag)
```sql
SELECT ServiceCategory, ServiceName, SUM(BilledCost) AS Custo
FROM cost.CostFact
WHERE Tag_Application = 'APP01'
  AND ChargePeriodStart >= '2026-08-01'
GROUP BY ServiceCategory, ServiceName
ORDER BY Custo DESC;
```

### Custo diário por assinatura
```sql
SELECT * FROM cost.vw_DailyBySubscription
WHERE UsageDate >= '2026-08-01'
ORDER BY UsageDate, SubscriptionName;
```

### Chargeback por centro de custo
```sql
SELECT * FROM cost.vw_ChargebackByCostCenter
WHERE BillingPeriod = '202608'
ORDER BY BilledCost DESC;
```

---

## Correlação de recursos (VM: size, OS, disco, rede)

No export, uma VM **não é uma única linha**. Ela aparece como vários meters, e
alguns recursos (disco, IP, bandwidth) têm `ResourceId` próprio, separado da VM.

Formas de correlacionar (da mais fraca à mais robusta):
- **Por ResourceGroup** — só funciona com 1 VM por RG.
- **Por convenção de nome** — agrupar por prefixo (ex.: `VM-BR-APP01_OsDisk`). Frágil.
- **Por Tags (recomendado)** — aplicar tag comum (`Application` / `ParentVM`) em
  todos os recursos e agrupar por ela.

> Pré-requisito nº 1 do projeto: padronizar uma tag de aplicação/parent em todos
> os recursos antes de construir o sistema.

---

## Observações importantes

- O layout do `manifest.json` pode variar levemente por versão do export.
  Na primeira execução, confira a estrutura real e ajuste `get_part_paths()`
  se necessário.
- O coletor busca o `manifest.json` mais recente dentro de
  `AZURE_EXPORT_DIRECTORY` e processa todos os manifests encontrados nesse
  prefixo. Para validar uma subscription específica, use um diretório
  específico do export (ex.: `exports/devtest-focus-cost`).
- Reprocessamento operacional: para refazer um blob já marcado como `DONE`,
  atualize `cost.IngestionLog.Status` para `ERROR` (ou remova a linha em
  ambiente de teste) e execute o coletor novamente.
- FOCUS combina **custo real (BilledCost)** e **amortizado (EffectiveCost)** no
  mesmo arquivo.
- Histórico de até **7 anos** disponível via export FOCUS.
- Para agendamento, prefira **Azure Function (Timer Trigger)** com Managed Identity.

---

## Próximos passos sugeridos

- Wrapper de Azure Function (Timer Trigger) para coleta diária automática.
- Camada de API .NET 8 sobre as views para o frontend.
- Relatórios Power BI conectados ao SQL Server (ou uso do FinOps Toolkit).
- Alertas de anomalia (aumento > 20% vs média dos últimos 7 dias).
