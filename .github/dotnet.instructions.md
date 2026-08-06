---
description: 'ASP.NET Core (.NET) + EF Core + SQL Server implementation and security best practices for the company standard stack, hosted on IIS with AD/Entra SSO.'
applyTo: '**/*.cs, **/*.csproj, **/*.cshtml, **/appsettings*.json, **/web.config'
---

# ASP.NET Core / .NET — Implementation & Security Instructions

These rules apply to all backend code and complement
`.github/copilot-instructions.md`. Target: **ASP.NET Core (.NET 8 LTS+)** REST API,
**EF Core + SQL Server**, hosted on **IIS**, authenticated via **AD/Entra SSO**.

## Architecture & Structure
- Use a layered solution: **API → Application → Domain → Infrastructure**.
  Keep controllers thin; business logic in Application/Domain services.
- Expose **versioned REST endpoints**; use **DTOs** at the API boundary and never
  return or bind EF entities directly (prevents over-posting / data leakage).
- Prefer constructor **dependency injection**; register services with correct
  lifetimes (`Scoped` for `DbContext`/per-request services, `Singleton` only for
  stateless/thread-safe types).
- Use `async`/`await` end-to-end for I/O; accept `CancellationToken` on public async
  methods.
- Validate input with data annotations or **FluentValidation**; reject invalid models
  early with clear `ProblemDetails` responses.

## Data Access (EF Core + SQL Server)
- Access SQL Server **only through EF Core**. **Never build SQL by string
  concatenation** — use LINQ or parameterized queries (`FromSqlInterpolated` /
  parameters) to prevent SQL injection.
- Provide **EF Core migrations** and also generate a `schema.sql` artifact for manual
  DB deployment (per company standard).
- Use `AsNoTracking()` for read-only queries; project to DTOs with `Select` to avoid
  fetching unnecessary columns/large payloads.
- Prevent N+1 queries (explicit `Include`/projection); paginate large result sets.
- Wrap multi-step writes in transactions where consistency is required.

## Configuration & Secrets
- **Never hardcode secrets, connection strings, or keys.** Use `appsettings.json` +
  environment overrides + **User Secrets** (dev) and a secure store (Key Vault /
  protected config or IIS-level protection) in production.
- Bind config to strongly-typed **options classes** (`IOptions<T>`).
- Flag any insecure pattern you encounter (plaintext secrets, disabled validation,
  overly permissive CORS, `TrustServerCertificate=True` in production).

## Security (mandatory)

### Authentication & Authorization
- Authenticate via **AD/Entra SSO** (Negotiate/Windows auth or Entra OpenID Connect).
  Do not build custom credential handling; avoid the ROPC password grant.
- **Authorization is always enforced on the backend**, on every endpoint — never rely
  on the frontend. Use `[Authorize]` with **role/policy-based** authorization
  (`AddAuthorization` policies); default to secure (`FallbackPolicy` requiring auth).
- Resolve the authenticated user from claims; map AD/Entra identity ↔ internal user
  record. Block **disabled users** and enforce least privilege.
- Guard all administrative endpoints; prevent **privilege escalation** and IDOR
  (verify the caller owns/what they can access, not just that they are authenticated).

### Transport, Headers & CORS
- Enforce **HTTPS** (`UseHttpsRedirection`, HSTS in production).
- Configure **CORS** with an explicit allow-list — never `AllowAnyOrigin` with
  credentials.
- Send security headers (CSP, `X-Content-Type-Options: nosniff`, `X-Frame-Options`/
  frame-ancestors, `Referrer-Policy`).
- Keep antiforgery/**CSRF** protection enabled for cookie-based flows; match the
  cookie/header names the Angular client expects.

### Data Protection & Sensitive Data
- Use the **ASP.NET Core Data Protection** API for tokens/cookies; persist and protect
  the key ring (restricted file-system ACLs or Key Vault) so keys survive app-pool
  recycles across IIS instances.
- Hash passwords/secrets with a strong algorithm (never store plaintext); encrypt
  sensitive data at rest where required.
- Apply **rate limiting** on public/auth endpoints to mitigate brute force/DoS.

### Logging & Error Handling
- Use structured logging (`ILogger`); **never log secrets, tokens, passwords, or
  PII**.
- Return generic error responses to clients (`ProblemDetails`); log full details
  server-side only. Do not expose stack traces or internal details in production.

## IIS Hosting
- Provide a `web.config` compatible with the **ASP.NET Core Module (ANCM)**
  (in-process by default); document required prerequisites (**.NET Hosting Bundle**,
  **URL Rewrite**, ARR if reverse-proxying).
- Use a dedicated app pool set to **No Managed Code**; run under a least-privilege
  identity with only the file-system/DB permissions it needs.

## Testing & Quality
- Unit-test Application/Domain logic; integration-test API + EF Core against a test
  SQL Server (or SQLite/in-memory only where semantics allow).
- Enable nullable reference types and treat warnings as errors where practical.
- All code comments, XML docs, commit messages, and documentation in **English**.
