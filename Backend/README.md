# AzureFinOps Backend (Module 2)

## Overview

This module exposes Azure cost analytics data through a layered ASP.NET Core Web API.

Architecture:
- API: HTTP boundary, Swagger, authentication and authorization.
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
- GET /api/v1/costs/monthly-trend-advanced
- GET /api/v1/costs/monthly-trend
- GET /api/v1/costs/daily-by-subscription
- GET /api/v1/costs/by-application
- GET /api/v1/costs/chargeback-by-cost-center
- GET /api/v1/costs/top-resources
- GET /api/v1/costs/top-vms
- GET /api/v1/costs/by-resource-category
- GET /api/v1/costs/resources-by-category/{categoryCode}
- GET /api/v1/commitments
- GET /api/v1/commitments/resources
- GET /api/v1/commitments/uncovered-resources

Common query parameters:
- startDate (yyyy-MM-dd)
- endDate (yyyy-MM-dd)
- subscriptionName
- billingPeriod
- resourceType
- categoryCode

## Swagger

Swagger UI:
- /swagger

OpenAPI JSON:
- /swagger/v1/swagger.json

## Local Run

1. Configure connection string in Backend/AzureFinOps.Api/appsettings.Development.json.

Example:

{
  "ConnectionStrings": {
    "AzureFinOps": "Server=YOUR_SQL_SERVER;Database=AzureFinOpsDb;Trusted_Connection=True;TrustServerCertificate=True"
  }
}

Or use environment variables:
- ConnectionStrings__AzureFinOps
- AZUREFINOPS_CONNSTRING

2. Build solution:
- dotnet build Backend/AzureFinOps.Backend.sln

3. Run API:
- dotnet run --project Backend/AzureFinOps.Api/AzureFinOps.Api.csproj

4. Open Swagger:
- http://localhost:5134/swagger

## Backend Publish

> For production use `deploy/scripts/build-release.ps1` + `deploy/scripts/deploy-api.ps1` (see [deploy/UPDATE.md](../deploy/UPDATE.md)). `publish-iis-site.ps1` below is kept for local tests only: it requires a local appsettings.json and puts the placeholder web.config in the output.

Publish backend only:
- dotnet publish Backend/AzureFinOps.Api/AzureFinOps.Api.csproj -c Release -o publish-site

Use script with frontend disabled:
- pwsh Backend/scripts/publish-iis-site.ps1 -CleanOutput -SkipFrontend

## Commitment / Reservations Notes

The Reservations module is implemented through the `CommitmentsController` and the commitment query service.

It exposes the following dashboard flows:
- `/api/v1/commitments` returns summary, commitment list, coverage and utilization context;
- `/api/v1/commitments/resources` returns resources consuming a specific reservation or savings plan;
- `/api/v1/commitments/uncovered-resources` lists compute resources without commitment coverage.

Permission caveat:
- Reservation data is tenant-level and requires the Azure RBAC role `Reservations Reader` for the tenant scope. Without it, the collector skips commitment data and the dashboard continues from FOCUS data only.

## Security Notes

- API endpoints in CostsController require authenticated users.
- Health endpoint is anonymous for operational probes.
- Do not store secrets in source control.
- Prefer integrated security or secure secret storage for SQL credentials.

## Frontend Deployment Guide

For full frontend deployment and IIS server setup, see Frontend/README.md.
