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
| `focus_schema_sqlserver.sql` | Cria schema `cost`, staging, tabela fato, função, procedure de merge e views |
| `collect_azure_costs.py` | Script de coleta: lê manifest, baixa parts, normaliza e carrega no SQL |
| `requirements.txt` | Dependências Python |
| `.env.example` | Modelo de variáveis de ambiente |

---

## Detalhamento do Schema SQL

- **`cost.Focus_Staging`** — carga bruta do export. Todas as colunas como texto
  para tolerar variações de versão FOCUS e problemas de locale/decimal.
- **`cost.CostFact`** — tabela fato tipada (`DECIMAL(38,10)`), com `BilledCost` e
  `EffectiveCost` separados, tags mais usadas já extraídas em colunas
  (`Tag_Application`, `Tag_CostCenter`, `Tag_Owner`, `Tag_Environment`).
- **`cost.fn_ExtractResourceGroup`** — extrai o Resource Group do `ResourceId`.
- **`cost.usp_MergeStagingToFact`** — MERGE idempotente (via `RowHash` SHA-256),
  com `TRY_CONVERT` seguro para tipos.
- **Views prontas**:
  - `cost.vw_DailyBySubscription` — custo diário por assinatura.
  - `cost.vw_CostByApplication` — custo consolidado por aplicação (VM + OS + disco + rede via tag).
  - `cost.vw_ChargebackByCostCenter` — showback/chargeback por centro de custo.

---

## Detalhamento do Script Python

O script segue o fluxo recomendado pela Microsoft (export → storage → ingestão),
usando o `manifest.json` para processar todos os *parts* na ordem correta:

1. Localiza o `manifest.json` da execução mais recente.
2. Baixa os parts (CSV ou Parquet).
3. Normaliza colunas (aliases para variações de versão FOCUS).
4. `BULK INSERT` no staging com `fast_executemany`.
5. Chama a procedure de merge (staging → fato).
6. Registra em `cost.IngestionLog` (idempotente — não reprocessa arquivo já carregado).

Autenticação via `DefaultAzureCredential`, permitindo uso de **Managed Identity**
quando executado dentro de uma Azure Function ou VM (sem segredos no código).

---

## Ordem de execução (passo a passo)

```text
1. Rodar focus_schema_sqlserver.sql no banco FinOps
2. pip install -r requirements.txt
3. Configurar .env (copiar de .env.example)
4. Configurar o Export FOCUS no Cost Management apontando p/ a Storage Account
5. python collect_azure_costs.py   (ou agendar via Azure Function Timer)
```

### Pré-requisitos de permissão
- **Cost Management Contributor** ou **Owner** no escopo do export
  (subscription, resource group ou billing account).
- **Storage Blob Data Contributor** na Storage Account (para a identidade do
  serviço de export e para a identidade que roda o coletor).
- ODBC Driver 18 for SQL Server instalado no host do coletor.

---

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
