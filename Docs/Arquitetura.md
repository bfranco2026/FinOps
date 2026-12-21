# Arquitetura

O FinOps junta os custos da Azure (exports FOCUS), o inventário e as reservas num banco SQL Server e os mostra em
dashboards web internos.

```mermaid
flowchart TD
    subgraph AZURE["Azure"]
        CM["Cost Management<br/>5 exports FOCUS diários (MonthToDate)"]
        BLOB[("Blob Storage<br/>manifest.json + parts")]
        ARM["Resource Graph, Reservations,<br/>Retail Prices, Cost Management API"]
        KV["Key Vault swm-kv-infra01<br/>app registration"]
        CM --> BLOB
    end

    subgraph SRV["pir-app-iis01 (gMSA SWMINTL\_svc_finops$)"]
        COL["Coletor Python<br/>task diária AzureFinOps-Collect"]
        API["API .NET 8 + Angular (wwwroot)<br/>site IIS FinOps"]
    end

    DB[("SQL Server pir-sql-db01<br/>banco FinOps, schema cost")]

    BLOB --> COL
    ARM --> COL
    KV -. identidade .-> COL
    KV -. identidade .-> API
    COL --> DB
    DB --> API
    ARM -- forecast --> API
    API --> USER(["Usuários do domínio<br/>https://finops.swmintl.com"])
```

## Componentes

| Componente | Pasta | O que faz | Documentação |
|---|---|---|---|
| Banco | `Data/AzureFinOps.Data-Modulo0` | Modelo EF Core, migrations, views e procedures do schema `cost` | [Banco.md](Banco.md) |
| Coletor | `Data/AzureFinOps.Collect-Modulo1` | Carrega os exports FOCUS, o inventário, as reservas e os preços; calcula o Custo por VM | [Coletor.md](Coletor.md) |
| API | `Backend` | API REST .NET 8 (`/api/v1`) sobre as views; serve o frontend | [API.md](API.md) |
| Frontend | `Frontend` | Dashboards Angular | [Frontend.md](Frontend.md) |
| Deploy | `deploy` | Instalação, atualização e scripts | [deploy/DEPLOY.md](../deploy/DEPLOY.md), [deploy/UPDATE_SUM.md](../deploy/UPDATE_SUM.md) |

## Dashboards

| Rota | Dashboard | Fonte principal |
|---|---|---|
| `/` | Main: custo mensal, por subscription, top recursos e forecast | `cost.CostFact`, Cost Management API |
| `/category-dashboard` | Custo por categoria técnica (VM, SQL, Backup, Storage, Network...) | `cost.vw_ResourceCategoryCost` |
| `/advisor-dashboard` | Azure Hybrid Benefit: VMs e SQL com e sem AHB, economia potencial | `cost.AzureInventory`, `cost.AzureRetailPrice` |
| `/reservations-dashboard` | Reservas e Savings Plans: utilização, cobertura, expiração, VMs sem cobertura | `cost.AzureCommitment`, views `vw_Commitment*` |
| `/vm-cost-dashboard` | Custo mensal por VM nos meses consolidados | Tabelas `cost.VmCost*` ([metodologia](Metodologia_Custo_por_VM.md)) |

## Segurança

- **Usuários:** autenticação Windows (Kerberos) no IIS. O acesso é restrito à lista `<authorization>` do `web.config`
  do servidor; a API exige usuário autenticado em todas as rotas, exceto `/healthz` e `/api/v1/health`.
- **Aplicação:** a API e o coletor rodam como a gMSA `SWMINTL\_svc_finops$` e acessam o SQL com Integrated Security.
- **Azure:** o app registration (Tenant, Client ID e Secret) fica **só** no Key Vault, lido com a managed identity do
  Azure Arc do servidor. Em produção, a API e o coletor recusam iniciar se encontrarem segredo em arquivo.

## Princípios

1. **Dado confiável primeiro:** a carga é idempotente (`RowHash` e `IngestionLog`) e reconcilia com o portal.
2. **Sem dependência externa em runtime:** gráficos nativos no Angular (ECharts), sem CDN, Power BI ou Grafana.
3. **FOCUS como modelo:** o banco segue as colunas FOCUS; o staging é texto e a conversão é feita no merge, para
   tolerar versões do export e locale.
4. **Banco versionado por migrations:** views e procedures entram nas migrations (arquivos `.sql`); o script de banco
   novo é sempre gerado delas, nunca editado à mão.
5. **Valores em UTC no banco**, convertidos só na tela.

## Roadmap

| Módulo | Situação |
|---|---|
| Main, Category, Advisor (AHB), Reservations, VM Cost | Em produção |
| Dashboards comparativos (mês a mês, período customizado, entre subscriptions) | Base pronta, em evolução |
| Consulta avançada (filtros dinâmicos, exportação) | Planejado |
| Relatórios agendados e e-mail (chargeback mensal) | Planejado |
| Administração (perfis, idiomas, parâmetros) | Planejado |
| Visão executiva mobile (PWA) | Planejado |
