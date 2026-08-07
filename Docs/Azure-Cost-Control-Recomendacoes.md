# Sistema de Controle de Custos Azure — Recomendações de Arquitetura

> Documento de apoio à decisão para construção de um sistema interno de controle de custos da Azure (SWM Brasil).
> Autor: Bruno Franco — IT Specialist
> Objetivo: comparar formas de coletar, armazenar e analisar dados de custo da Azure de forma independente do portal.

---

## Sumário Executivo

| # | Abordagem | Fonte de dados | Melhor para | Complexidade |
|---|-----------|----------------|-------------|--------------|
| 1 | Export diário para Storage Account | Cost Management Exports (CSV/Parquet) | Grandes volumes, histórico, base do sistema | Baixa/Média |
| 2 | Cost Details API | Cost Management REST API | Dados sob demanda, datasets pequenos | Média/Alta |
| 3 | Modelo FinOps com FOCUS | Export FOCUS | Padronização, multi-cloud, corporativo | Média |
| 4 | Híbrido (recomendado) | Export + Resource Graph + Advisor | Solução completa e enriquecida | Média/Alta |

---

## Opção 1 — Export diário para Storage Account (base recomendada)

Método recomendado pela Microsoft para grandes volumes de dados de custo.

```text
Azure Cost Management
        |
        v
Daily Export (CSV ou Parquet)
        |
        v
Storage Account
        |
        +--> Azure Function
        +--> Logic App
        +--> ETL .NET
        |
        v
SQL Server
        |
        v
Portal de Custos
```

### Vantagens
- Método recomendado pela Microsoft para grandes volumes.
- Não sofre com limites (rate limit) de API.
- Histórico completo (até 7 anos via export).
- Permite reprocessar meses anteriores.
- Menor risco de perda de dados.

### Modelo de dados sugerido (tabela fato)
```sql
CostFact
---------
UsageDate
SubscriptionId
SubscriptionName
ResourceGroup
ResourceId
ResourceType
ServiceName
Location
MeterCategory
MeterName
Tags
CostUSD
Currency
```

---

## Opção 2 — Cost Details / Cost Management API

```text
Seu Sistema
      |
      v
Cost Management API
      |
      v
JSON / CSV
      |
      v
Banco
```

### Vantagens
- Dados quase em tempo real (refresh a cada 4h).
- Consulta sob demanda.
- Não exige Storage Account.

### Desvantagens
- Mais complexo de implementar.
- Rate limit (recomendado no máximo 1 consulta/dia por escopo).
- Para grandes volumes a Microsoft recomenda Exports.
- Datasets acima de 2 GB/mês devem migrar para Exports.

---

## Opção 3 — Modelo FinOps usando FOCUS

FOCUS = **FinOps Open Cost and Usage Specification** — schema aberto e padronizado para dados de custo de nuvem, mantido pela FinOps Foundation (Linux Foundation).

### Por que considerar
- Padrão de mercado (Azure, AWS, GCP, Oracle usam).
- Colunas e semântica consistentes entre nuvens.
- Combina custo real (BilledCost) e amortizado (EffectiveCost) no mesmo arquivo.
- Reduz tempo de processamento e custo de storage/compute.
- Estrutura já preparada para FinOps corporativo.

### Colunas-chave (exemplos)
| Coluna FOCUS | Descrição | Equivalente Azure |
|--------------|-----------|-------------------|
| BilledCost | Valor faturado da cobrança | CostInBillingCurrency |
| EffectiveCost | Custo amortizado (inclui descontos de commitment) | Visão amortizada |
| ChargePeriodStart / End | Início/fim do período da cobrança (UTC) | Date |
| ServiceCategory | Classificação de alto nível (Compute, Storage...) | ServiceFamily |
| ServiceName | Nome do serviço | MeterCategory |
| ResourceId | Identificador único do recurso (ARM path) | ResourceId |
| ResourceName | Nome do recurso | ResourceName |
| ChargeCategory | Tipo de cobrança (Usage, Purchase, Tax, Credit) | ChargeType |
| CommitmentDiscountId | Reserva ou savings plan | BenefitId |
| PricingUnit | Unidade de preço | UnitOfMeasure |

---

## Opção 4 — Híbrido (recomendação final)

Combina a robustez do Export com o enriquecimento de metadados de outras fontes Azure.

### Importação diária
```text
Azure Export (FOCUS)
      |
      v
Storage Account
      |
      v
SQL Server
```

### Dados auxiliares para enriquecimento
- Azure Resource Graph
- Azure Advisor
- Azure Reservations
- Azure Savings Plan
- Azure Tags

### Exemplo de visão enriquecida
```text
Subscription
 └─ Resource Group
      └─ VM
           ├─ Custo Atual
           ├─ Owner
           ├─ Ambiente
           ├─ Centro de Custo
           ├─ Savings Plan
           └─ Reserved Instance
```

### Arquitetura alvo (.NET 8 + SQL Server)
```text
Azure Cost Management Export (FOCUS)
                |
                v
Storage Account
                |
                v
Azure Function (Timer)
                |
                v
SQL Server
                |
                +--> API .NET 8
                +--> React / Angular
                +--> Power BI
```

---

## Funcionalidades que agregam valor

### Dashboard Executivo
```text
Gasto mês atual
Forecast
Variação vs mês anterior
Top 10 subscriptions
Top 10 resource groups
```

### Showback / Chargeback (via tags)
```text
CostCenter=BRASIL
CostCenter=FRANCE
CostCenter=IT
CostCenter=R&D
```

### Alertas
```text
Subscription > USD 5000
Aumento > 20% vs últimos 7 dias
```

### Recomendações automáticas
- Azure Advisor
- Reserved Instances
- Savings Plans
- Azure Hybrid Benefit

---

## Recomendação final

Começar pela **Opção 1 / 4** usando **Export em formato FOCUS** para Storage Account, ingestão via Azure Function para SQL Server, e camada de API .NET 8 + frontend. Isso garante independência do portal, histórico ilimitado, suporte a múltiplas subscriptions e base pronta para um modelo FinOps corporativo.
