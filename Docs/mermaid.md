# 🏗️ Arquitetura do Aplicativo Web de Custos Azure

```mermaid
flowchart TD

    %% Coleta de Dados
    A[Azure Cost Management API] --> B[Backend .NET CSharp]
    A2[Export CSV/JSON] --> B

    %% Python opcional
    P[Python ETL/Analytics] --> B

    %% Backend
    B --> D[(SQL Server)]
    B --> F[APIs REST]

    %% Frontend
    F --> G[Angular + TypeScript]
    G --> H[TailwindCSS / Angular Material]
    G --> I[Highcharts / ECharts]

    %% Relatórios Premium
    F --> J[Power BI Embedded]
    F --> K[Grafana Managed]

    %% Usuário
    G --> U[Usuário Final]
    J --> U
    K --> U
