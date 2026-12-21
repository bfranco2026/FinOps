# AzureFinOps Frontend (Modules 3 and 4)

## Overview

This module contains the Angular frontend dashboard.

Key points:
- Angular standalone architecture.
- Tailwind-based styling with brand tokens.
- ECharts for dashboard visualizations.
- Same-origin runtime model with backend API under /api/v1.
- Main Cost dashboard delivered (Module 3).
- Category dashboard delivered (Module 4) with synchronized filters and URL state persistence.

Main frontend routes:

- `/` → Main Cost dashboard
- `/category-dashboard` → Category dashboard
- `/advisor-dashboard` → Advisor dashboard
- `/reservations-dashboard` → Reservations and Savings Plans dashboard

## Prerequisites (Build Machine)

Required to build frontend artifacts:
- Node.js 20+ or 22+ (LTS recommended).
- npm (comes with Node.js).

Check versions:
- node --version
- npm --version

Install dependencies:
- cd Frontend
- npm install

## Local Development

Run development server with API proxy:
- npm start

This uses proxy.conf.json so frontend calls to /api target local backend without CORS changes.

Build production bundle:
- npm run build

Output folder:
- Frontend/dist/azurefinops-frontend/browser

## Reservations Dashboard

The Reservations dashboard is implemented with the same Angular shell as the other dashboards and pulls data from the commitment API.

Key capabilities:
- commitment summary KPIs for active reservations, utilization and renewal risk;
- filtered commitment table with utilization bars;
- resource drill-down for covered VM consumption;
- uncovered-resource list for on-demand compute without reservation coverage.

## Deployment Model (IIS)

> **Production install and update:** follow [deploy/DEPLOY.md](../deploy/DEPLOY.md) and [deploy/UPDATE.md](../deploy/UPDATE.md). The sections below are background and may be outdated.

This project is deployed together with the backend in one IIS site:

- Site root: backend published files (web.config, appsettings, dll/exe).
- Site root/wwwroot: frontend static files (index.html, js, css, assets).

Runtime routes:
- Frontend pages: /
- API endpoints: /api/v1/*
- Swagger: /swagger

## Server Setup (Windows Server + IIS)

### 1) Install IIS role and features

PowerShell as Administrator:
- Install-WindowsFeature Web-Server, Web-WebServer, Web-Common-Http, Web-Default-Doc, Web-Static-Content, Web-Http-Errors, Web-Http-Logging, Web-Request-Monitor, Web-Stat-Compression, Web-Filtering, Web-Windows-Auth, Web-Mgmt-Tools

### 2) Install .NET Hosting Bundle (required for ASP.NET Core in IIS)

Download and install:
- https://aka.ms/dotnet/8.0/dotnet-hosting-win.exe

Silent install example:
- Start-Process "C:\Temp\dotnet-hosting-win.exe" -ArgumentList "/install /quiet /norestart OPT_NO_X86=1" -Wait

Restart IIS:
- iisreset

Validate IIS module:
- & "$env:windir\System32\inetsrv\appcmd.exe" list modules /text:name | Select-String AspNetCoreModuleV2

### 3) Validate runtime on server

- & "C:\Program Files\dotnet\dotnet.exe" --list-runtimes

Expected:
- Microsoft.AspNetCore.App 8.x
- Microsoft.NETCore.App 8.x

## Publish and Package

From repository root:
- pwsh .\Backend\scripts\publish-iis-site.ps1 -CleanOutput

What this script does:
- Publishes backend to publish-site.
- Builds frontend with npm run build.
- Copies Frontend/dist/.../browser to publish-site/wwwroot.
- Validates publish-site/web.config and publish-site/wwwroot/index.html.

Alternative backend-only mode:
- pwsh .\Backend\scripts\publish-iis-site.ps1 -CleanOutput -SkipFrontend

## IIS Site Configuration

1. Create folder on server, for example:
- C:\inetpub\FinOps

2. Copy all files from local publish-site to server folder.

3. Create IIS site pointing to C:\inetpub\FinOps.

4. Application Pool:
- .NET CLR version: No Managed Code
- Managed pipeline mode: Integrated

5. Authentication:
- Enable Windows Authentication (if corporate SSO required).
- Disable Anonymous Authentication only if your auth model requires it.

6. Ensure file system permissions for app pool identity on C:\inetpub\FinOps.

## Post-Deployment Validation

Validate these URLs:
- http://<server>/
- http://<server>/api/v1/health
- http://<server>/swagger

If root fails with 500.19:
- Check web.config encoding and syntax.
- Confirm AspNetCoreModuleV2 is installed.

If frontend loads but API fails:
- Confirm backend process started.
- Confirm appsettings connection string is valid.
- Check Event Viewer and IIS logs.

## Troubleshooting Checklist

1. dotnet command not recognized in shell:
- Use full path C:\Program Files\dotnet\dotnet.exe.

2. 500.19 with code 0x8007000d:
- Usually invalid web.config or missing IIS ASP.NET Core module.

3. API path duplication (/api/api/...):
- Frontend must use base /api/v1 once.

4. Frontend not updating after deploy:
- Clear browser cache or deploy with fresh hashed assets from latest build.
