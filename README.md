# AzureFinOps Project

AzureFinOps is an internal cost management platform to ingest Azure FOCUS exports, persist normalized data in SQL Server, expose secure REST APIs, and deliver dashboards for FinOps analysis.

## Current Status

- Module 0 (Data foundation): implemented and validated with EF Core migrations and SQL programmability.
- Module 1 (Collection/ingestion): implemented and validated with operational runbook.
- Module 2 (Backend API): implemented and expanded with Azure forecast endpoints and IIS publishing flow.
- Module 3 (Main dashboard): implemented with Angular, ECharts, KPI cards, subscription filter, and forecast integration.
- Module 4 (Category dashboard): implemented with category filters, chart, top resources, and URL state persistence.
- Module 5 (Advisor dashboard): implemented as the first advanced dashboard extension.
- Module 6 (Comparative dashboards): in continuous evolution, with the base structure in place.
- Module 7 (Reservations / Savings Plans): implemented and available through the backend and dedicated frontend dashboard.
- Module 8+ (Advanced operations, reports, and administration): planned.

## Repository Structure

- Backend/: ASP.NET Core API solution (Module 2)
- Data/AzureFinOps.Data-Modulo0/: EF Core data model, migrations, SQL artifacts (Module 0)
- Data/AzureFinOps.Collect-Modulo1/: Python collector and operational scripts (Module 1)
- Docs/: implementation plans, test plans, and architecture notes

## Standard Stack

- Database: SQL Server
- Backend: ASP.NET Core (.NET 8)
- Frontend: Angular + TypeScript (Modules 3 and 4 delivered)
- Hosting: Windows Server + IIS
- Authentication: Active Directory / Windows Authentication

## Module Documentation

- Module implementation map: Docs/Implemntação_por_modulos.md
- Phase 1 test plan: Docs/TestPlan_phase1.md
- Phase 2 test plan: Docs/TestPlan_phase2.md
- Data module guide: Data/AzureFinOps.Data-Modulo0/README.md
- Collection module guide: Data/AzureFinOps.Collect-Modulo1/Readme.md
- Backend module guide: Backend/README.md
- Frontend module guide: Frontend/README.md
- Category dashboard guide: Frontend/Docs/CATEGORY_DASHBOARD.md
- Reservations dashboard: implemented in the Angular route /reservations-dashboard and backed by /api/v1/commitments endpoints

## Build and Run

Data module:
- dotnet build Data/AzureFinOps.Data-Modulo0/AzureFinOps.Data.csproj

Backend module:
- dotnet build Backend/AzureFinOps.Backend.sln
- dotnet run --project Backend/AzureFinOps.Api/AzureFinOps.Api.csproj

Collection module:
- run Data/AzureFinOps.Collect-Modulo1/run_collect.ps1 with configured env/venv

## Deployment Notes

**Install / update guides: [deploy/](deploy/)** — [DEPLOY.md](deploy/DEPLOY.md) (clean install), [UPDATE.md](deploy/UPDATE.md) (updates, rollback), [UPDATE_SUM.md](deploy/UPDATE_SUM.md) (command cheat sheet), [FinOps Server.md](deploy/FinOps%20Server.md) (server layout). Scripts in `deploy/scripts`.

- SQL schema is managed by EF Core migrations and generated schema.sql.
- The production web.config lives only on the server (template: `deploy/iis/web.config.template`); deploys never overwrite it.
- Production connection strings and secrets must be provided via secure configuration (not source control).

## Recent Updates (2026-09)

Backend:
- Added Reservations/Savings Plans commitment support via `CommitmentsController` and `ICommitmentQueryService`.
- Implemented commitment dashboard endpoints: `/api/v1/commitments`, `/api/v1/commitments/resources`, and `/api/v1/commitments/uncovered-resources`.
- Added SQL coverage and utilization views for commitment analysis: `vw_CommitmentCoverage`, `vw_CommitmentUtilization`, and `vw_UncoveredComputeResources`.
- Completed final classification rules for Reservations, VM scope, and Network family in `cost.vw_ResourceCategoryCost` and kept EF migrations aligned with the live database.

Frontend:
- Implemented dedicated Reservations dashboard route `/reservations-dashboard` with filters, KPI cards, commitment utilization bars, and uncovered-resource views.
- Added commitment insight drill-down to show which resources consume each reservation or savings plan benefit.
- Kept the dashboard aligned with the same shell and UX patterns used by the main cost and category screens.

Validation:
- `dotnet ef database update`: passed.
- `dotnet ef migrations script --idempotent --output ./schema.sql`: passed and generated deployment SQL artifact.
- Reservation and VM classification validation against FinOpsTest database: passed for live sample data.


