# AzureFinOps Project

AzureFinOps is an internal cost management platform to ingest Azure FOCUS exports, persist normalized data in SQL Server, expose secure REST APIs, and deliver dashboards for FinOps analysis.

## Current Status

- Module 0 (Data foundation): implemented and validated with EF Core migrations and SQL programmability.
- Module 1 (Collection/ingestion): implemented and validated with operational runbook.
- Module 2 (Backend API): implemented (v1) with layered architecture and Swagger.
- Module 3+ (Dashboards and advanced features): planned.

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


