### 🏗️ Arquitetura do AzureFinOps (atualizada — modular)

```mermaid
flowchart TD
    %% ===== Coleta (Azure faz sozinho) =====
    subgraph AZURE["Azure - automatico"]
        CM[Azure Cost Management]
        EX["Export FOCUS por subscription<br/>Diario"]
        BLOB[("Blob Storage<br/>cost-exports / focus<br/>manifest.json + parts")]
        CM --> EX --> BLOB
    end

    %% ===== Modulo 1: Ingestao =====
    subgraph M1["Modulo 1 — Ingestao"]
        ING["collect_azure_costs.py<br/>OU PowerShell + bcp<br/>le manifest e normaliza"]
    end
    BLOB --> ING

    %% ===== Modulo 0: Fundacao de dados =====
    subgraph M0["Modulo 0 — Fundacao de Dados"]
        STG[cost.Focus_Staging]
        FACT[(cost.CostFact)]
        VIEWS["Views:<br/>DailyBySubscription<br/>CostByApplication<br/>ChargebackByCostCenter"]
        ING --> STG --> FACT --> VIEWS
    end

    %% ===== Versionamento do banco =====
    subgraph VER["Versionamento do banco"]
        EFM["EF Core migrations<br/>ambientes em uso"]
        SQLX["Script SQL exportado<br/>novos ambientes"]
        EFM -->|gera| SQLX
    end
    EFM -.-> M0
    SQLX -.-> M0

    %% ===== Modulo 2: Backend =====
    subgraph M2["Modulo 2 — Backend"]
        API["API REST .NET 8 + EF Core<br/>Windows Auth / Entra ID"]
        VIEWS --> API
    end

    %% ===== Modulo 3+: Frontend =====
    subgraph M3["Modulo 3+ — Frontend"]
        NG[Angular + TypeScript]
        UI["Tailwind / Angular Material<br/>ECharts / Highcharts<br/>TODOS os graficos nativos<br/>empacotados localmente"]
        API --> NG --> UI
    end

    %% ===== Usuario =====
    UI --> USER([Usuario Final])
```

#### Legenda de responsabilidades
- **Azure**: gera o export FOCUS e grava no Blob (sem código seu).
- **Módulo 1**: ingestão idempotente (Python recomendado; PowerShell alternativo).
- **Módulo 0**: banco tipado, staging → fato → views (fundação).
- **Versionamento**: EF Core migrations (ambientes em uso) → exporta script SQL (novos ambientes).
- **Módulo 2**: API .NET 8 sobre as views, autenticação corporativa.
- **Módulo 3+**: dashboards Angular com **todos os gráficos nativos e libs locais** (sem Power BI / Grafana, zero dependência externa).
