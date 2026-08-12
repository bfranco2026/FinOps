# AzureFinOps Project

AzureFinOps is an internal cost management platform to ingest Azure FOCUS exports, persist normalized data in SQL Server, expose secure REST APIs, and deliver dashboards for FinOps analysis.

## Current Status

- Module 0 (Data foundation): implemented and validated with EF Core migrations and SQL programmability.
- Module 1 (Collection/ingestion): implemented and validated with operational runbook.
- Module 2 (Backend API): implemented and expanded with Azure forecast endpoints and IIS publishing flow.
- Module 3 (Main dashboard): implemented with Angular, ECharts, KPI cards, subscription filter, and forecast integration.
- Module 4+ (Advanced dashboards and features): planned.

## Repository Structure

- Backend/: ASP.NET Core API solution (Module 2)
- Data/AzureFinOps.Data-Modulo0/: EF Core data model, migrations, SQL artifacts (Module 0)
- Data/AzureFinOps.Collect-Modulo1/: Python collector and operational scripts (Module 1)
- Docs/: implementation plans, test plans, and architecture notes

## Standard Stack

- Database: SQL Server
- Backend: ASP.NET Core (.NET 8)
- Frontend: Angular + TypeScript (planned/next phase)
- Hosting: Windows Server + IIS
- Authentication: Active Directory / Windows Authentication

## Module Documentation

- Module implementation map: Docs/Implemntação_por_modulos.md
- Phase 1 test plan: Docs/TestPlan_phase1.md
- Data module guide: Data/AzureFinOps.Data-Modulo0/README.md
- Collection module guide: Data/AzureFinOps.Collect-Modulo1/Readme.md
- Backend module guide: Backend/README.md

## Build and Run

Data module:
- dotnet build Data/AzureFinOps.Data-Modulo0/AzureFinOps.Data.csproj

Backend module:
- dotnet build Backend/AzureFinOps.Backend.sln
- dotnet run --project Backend/AzureFinOps.Api/AzureFinOps.Api.csproj

Collection module:
- run Data/AzureFinOps.Collect-Modulo1/run_collect.ps1 with configured env/venv

## Deployment Notes

- SQL schema is managed by EF Core migrations and generated schema.sql.
- Backend includes web.config for IIS hosting with ASP.NET Core Module.
- Production connection strings and secrets must be provided via secure configuration (not source control).

## Recent Updates (2026-08)

Backend:
- Added endpoint `GET /api/v1/costs/azure-forecast-by-subscription` for monthly forecast by subscription.
- Added endpoint `GET /api/v1/costs/azure-forecast-remaining-year-by-subscription` for current-year remaining forecast by subscription.
- Extended `ICostQueryService` and `CostQueryService` with direct subscription-scope forecast strategy and remaining-year forecast retrieval.
- Published backend and frontend bundle together through `Backend/scripts/publish-iis-site.ps1` and validated output structure.

Frontend:
- Implemented top compact subscription filter below dashboard title.
- Updated annual chart legend to visual-only behavior and moved it to the chart footer.
- Removed legend click filtering so only top filter controls subscription selection.
- Refined KPI semantics to align with Azure portal expectations:
	- Monthly: `Actual cost`, `Forecast end of month`, `Saving vs previous month`.
	- Yearly: `Actual cost year to date`, `Forecast year end`, `Saving year vs previous year`.
- Added local caching for forecast API calls and isolated forecast endpoint failures so annual forecast failures do not clear monthly forecast data.

Validation:
- `dotnet build` (Backend): passed.
- `npm run build` (Frontend): passed.
- IIS publish script: completed successfully.


