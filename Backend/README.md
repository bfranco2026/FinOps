# AzureFinOps Backend (Modulo 2)

## Overview

This module exposes Azure cost analytics data through a layered ASP.NET Core Web API.

Architecture:
- API: HTTP boundary, Swagger, authentication/authorization.
- Application: contracts and query models.
- Domain: domain-level concepts.
- Infrastructure: data access and dependency injection wiring.

Projects:
- AzureFinOps.Api
- AzureFinOps.Application
- AzureFinOps.Domain
- AzureFinOps.Infrastructure

## Technology Stack

- .NET 8
- ASP.NET Core Web API
- Entity Framework Core + SQL Server provider
- Windows Authentication (Negotiate)
- Swagger/OpenAPI (Swashbuckle)

## Endpoints (v1)

Base route: /api/v1

- GET /api/v1/health
- GET /costs/daily-by-subscription
- GET /costs/by-application
- GET /costs/chargeback-by-cost-center

Query parameters supported by cost endpoints:
- startDate (yyyy-MM-dd)
- endDate (yyyy-MM-dd)
- subscriptionId
- billingPeriod

## Swagger

Swagger UI is enabled at:
- /swagger

OpenAPI JSON is available at:
- /swagger/v1/swagger.json

## Publish Layout Pattern (IIS)

Expected site structure:
- Site root: backend binaries (`*.dll`), `web.config`, `appsettings*.json`.
- Site root/wwwroot: compiled frontend static files (Angular `dist/.../browser`).

Runtime behavior configured in API:
- Static files are served from `wwwroot`.
- SPA fallback serves `wwwroot/index.html` only for non-file, non-API routes.
- Routes starting with `/api`, `/swagger`, and `/healthz` are excluded from SPA fallback.

To avoid malformed URLs like `/api/api/...` in frontend calls:
- Use a single base prefix in frontend: `/api/v1`.
- Do not concatenate another `/api` in endpoint paths.
- Example:
  - Correct: base `/api/v1` + endpoint `/costs/by-application` => `/api/v1/costs/by-application`
  - Incorrect: base `/api` + endpoint `/api/v1/costs/by-application` => `/api/api/v1/costs/by-application`

## Local Run

1. Configure connection string in AzureFinOps.Api/appsettings.Development.json:

{
  "ConnectionStrings": {
    "AzureFinOps": "Server=YOUR_SQL_SERVER;Database=AzureFinOpsDb;Trusted_Connection=True;TrustServerCertificate=True"
  }
}

Or use environment variable:
- ConnectionStrings__AzureFinOps
- AZUREFINOPS_CONNSTRING

2. Build solution:
- dotnet build Backend/AzureFinOps.Backend.sln

3. Run API:
- dotnet run --project Backend/AzureFinOps.Api/AzureFinOps.Api.csproj

4. Open Swagger:
- http://localhost:5134/swagger

## IIS Deployment (Windows Server)

Prerequisites:
- .NET 8 Hosting Bundle installed on server.
- IIS with ASP.NET Core Module V2.
- SQL Server connectivity from IIS host.
- Application Pool set to No Managed Code.

Publish:
- dotnet publish Backend/AzureFinOps.Api/AzureFinOps.Api.csproj -c Release -o publish

Automated publish script:
- pwsh Backend/scripts/publish-iis-site.ps1 -CleanOutput -FrontendDistPath Frontend/dist/<app>/browser
- Default output folder: publish-site (repository root)

Backend-only publish (without frontend copy):
- pwsh Backend/scripts/publish-iis-site.ps1 -CleanOutput -SkipFrontend

Frontend copy step (before go-live):
1. Build Angular frontend.
2. Copy generated files from `Frontend/.../dist/.../browser` to `publish-site/wwwroot`.
3. Ensure `publish-site/wwwroot/index.html` exists.

IIS site setup:
1. Create a new IIS site pointing to publish folder.
2. Use dedicated app pool (No Managed Code).
3. Set environment-specific connection string in appsettings.Production.json or environment variables.
4. Ensure Windows Authentication is enabled when using Negotiate.
5. Keep web.config from publish output (already included in project).

Health check:
- GET /api/v1/health

## Security Notes

- API endpoints in CostsController require authenticated users.
- Health endpoint is anonymous for operational probes.
- Do not store secrets in source control.
- Prefer integrated security or secure secret storage for SQL credentials.
