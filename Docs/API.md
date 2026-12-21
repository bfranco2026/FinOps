# API

API REST .NET 8 em `Backend`, publicada no IIS junto com o frontend (`wwwroot`). Base: `/api/v1`.

| Projeto | Papel |
|---|---|
| `AzureFinOps.Api` | Controllers, autenticação, Swagger, fallback da SPA |
| `AzureFinOps.Application` | Contratos (interfaces de consulta e modelos) |
| `AzureFinOps.Domain` | Conceitos de domínio |
| `AzureFinOps.Infrastructure` | Consultas EF Core sobre o banco, forecast da Azure, Key Vault, validação de segurança |
| `AzureFinOps.Tests` | Testes xUnit |

O acesso a dados usa o `AzureFinOpsDbContext` do projeto `Data/AzureFinOps.Data-Modulo0`.

## Endpoints

| Rota | Uso |
|---|---|
| `GET /costs/monthly-trend`, `/costs/monthly-trend-advanced` | Tendência mensal (Main) |
| `GET /costs/daily-by-subscription`, `/costs/by-application`, `/costs/chargeback-by-cost-center` | Agregações das views |
| `GET /costs/top-resources`, `/costs/top-vms` | Rankings |
| `GET /costs/by-resource-category`, `/costs/resources-by-category/{categoryCode}` | Dashboard Category |
| `GET /costs/azure-forecast-by-subscription`, `/costs/azure-forecast-remaining-year-by-subscription` | Forecast (Cost Management API) |
| `GET /advisors/hybrid-benefit` | Dashboard Advisor (AHB) |
| `GET /commitments`, `/commitments/resources`, `/commitments/uncovered-resources` | Dashboard Reservations |
| `GET /vm-costs/periods`, `/summary`, `/per-vm`, `/vm-history` | Dashboard VM Cost |
| `GET /vm-costs/summary/export.csv`, `/vm-costs/per-vm/export.csv` | CSVs do VM Cost |
| `GET /health` e `GET /healthz` (fora de `/api/v1`) | Saúde, anônimos |

Parâmetros comuns: `startDate`, `endDate` (`yyyy-MM-dd`), `billingPeriod` (`AAAAMM`), `subscriptionName`,
`resourceType`, `categoryCode`. O contrato completo está no Swagger.

## Segurança

- Autenticação Windows (Negotiate). Todas as rotas exigem usuário autenticado, exceto as de saúde.
- Em `Production`, a API **não inicia** se encontrar `AZURE_CLIENT_SECRET` (ou `AZURE_TENANT_ID`/`AZURE_CLIENT_ID`) no
  ambiente, senha ou `REPLACE_WITH` na connection string, ou `KeyVault__Uri` vazio (`ProductionSecurityValidator`).
- O app registration do forecast é lido do Key Vault. Sem o vault, os dashboards funcionam e só o forecast fica vazio.
- Swagger só em `Development`.

## Rodar no PC

```powershell
$env:ConnectionStrings__AzureFinOps = 'Server=<sql de teste>;Database=FinOps;Trusted_Connection=True;TrustServerCertificate=True;'
dotnet build Backend\AzureFinOps.Backend.sln
dotnet run --project Backend\AzureFinOps.Api\AzureFinOps.Api.csproj
```

- Swagger: `http://localhost:5134/swagger`. O frontend em modo dev (`npm start`) chama esta API pelo proxy.
- Fora de produção, a connection string também pode vir de `AZUREFINOPS_CONNSTRING` ou do
  `appsettings.Development.json` (não versionado). Para o forecast, faça `az login`.
- Testes: `dotnet test Backend\AzureFinOps.Backend.sln`.
- Rode num terminal **fora do VS Code**: o terminal dele quebra o `dotnet` (erro `MSB4062`).

Publicação em produção: [deploy/UPDATE.md](../deploy/UPDATE.md) §5.
