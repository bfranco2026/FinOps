# Copilot Repository Instructions — Company Standard

These instructions are **always on** for every Copilot request in this repository.
They define the mandatory technology stack and engineering conventions that apply to
**both** greenfield projects and migrations. Task-specific workflows live in
`.github/prompts/` (see `new-application.prompt.md` and `convert-application.prompt.md`).

## 1. Mandatory Technology Stack

Every application in this organization MUST use:

| Layer            | Standard                                                        |
|------------------|-----------------------------------------------------------------|
| Database         | **Microsoft SQL Server** (accessed via **Entity Framework Core**) |
| Backend          | **ASP.NET Core (.NET 8 LTS or newer)** — REST API               |
| Frontend         | **Angular (latest LTS) + TypeScript** (strict mode)             |
| Hosting          | **Windows Server / IIS** for both API and frontend              |
| Authentication   | **SSO via Active Directory / Entra ID** (no manual profile selection) |

Do **not** introduce external PaaS/BaaS dependencies (Supabase, Vercel, Firebase,
PostgreSQL, serverless edge functions, third-party CDNs, etc.). Everything must run
self-contained on internal IIS servers.

## 2. Backend Conventions (.NET)

- Layered architecture: **API → Application → Domain → Infrastructure**.
- Expose functionality as versioned REST endpoints; use DTOs at the API boundary
  (never expose EF entities directly).
- Data access through **EF Core** with `AppDbContext`; generate **EF Core migrations**
  and also produce a `schema.sql` artifact for manual DB deployment.
- Authorization is **always enforced on the backend** (middleware/claims), never only
  on the frontend. Guard admin endpoints and prevent privilege escalation.
- Configuration via `appsettings.json` + environment overrides. **Never hardcode
  secrets or connection strings**; flag any insecure practice you find.
- Provide a `web.config` compatible with **IIS + ASP.NET Core Module (out-of-process
  or in-process)**; document any required IIS modules (e.g., **URL Rewrite**,
  **ARR** if reverse-proxying).

## 3. Frontend Conventions (Angular / TypeScript)

- Angular with **TypeScript strict mode** enabled; use standalone components and the
  Angular CLI project structure.
- Structure by feature modules; use services for API access (`HttpClient`) and
  reactive patterns (RxJS / signals) where appropriate.
- No calls to public CDNs or external APIs at runtime — bundle all assets locally so
  the app works on an isolated IIS server.
- Build for production (`ng build`) and serve the static output from IIS; provide the
  IIS rewrite rules needed for Angular client-side routing (deep-link fallback to
  `index.html`).
- Support a **preferred-language / i18n** mechanism without breaking existing screens.

## 4. Security & Quality Baseline

- Backend-side validation and authorization for every request.
- Block disabled users; audit administrative actions and role changes.
- No secrets in source control; use secure configuration.
- Keep the solution simple, maintainable, and pragmatic — do not add files,
  libraries, or abstractions without a clear justification.

## 5. Language & Documentation

- All **code comments, commit messages, and documentation must be written in English**
  for consistency, even when discussion happens in another language.
- Keep a `README.md` up to date with: project status, architecture, tech stack,
  frontend + backend docs, and full deployment procedure (IIS setup, database
  creation, connection configuration, build commands).

## 6. IIS Deployment Requirements (both API and frontend)

Any deliverable MUST include a deployment procedure covering:
1. IIS site/app-pool creation and configuration (No Managed Code pool for .NET Core).
2. SQL Server database creation (EF migrations **and** `schema.sql`).
3. Wiring the app to the database (connection string / integrated security).
4. Backend and frontend build/compile commands.
5. Required IIS modules (URL Rewrite, ANCM, ARR) and any prerequisites
   (.NET Hosting Bundle, Node for build).
