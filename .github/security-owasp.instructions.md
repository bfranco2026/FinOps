---
description: 'Cross-cutting OWASP-aligned security standards applied across the full stack (Angular frontend + .NET API + SQL Server on IIS).'
applyTo: '**/*.ts, **/*.cs, **/*.sql, **/*.html, **/web.config, **/appsettings*.json'
---

# Security (OWASP-Aligned) — Cross-Cutting Instructions

Full-stack security rules aligned with the **OWASP Top 10**. These apply across
frontend, backend, and database code and reinforce the language-specific instruction
files. When in doubt, choose the more secure option and flag risky patterns.

## A01 — Broken Access Control
- Enforce **authorization on the backend for every request** — never trust the client.
  Frontend guards/UI hiding are UX only.
- Apply **least privilege** and deny-by-default (secure fallback policy). Verify object
  ownership to prevent IDOR; block disabled users; protect admin endpoints explicitly.

## A02 — Cryptographic Failures
- **HTTPS everywhere** (HSTS in production). Never transmit secrets/PII over HTTP.
- Encrypt sensitive data at rest (TDE / Always Encrypted for sensitive columns); hash
  passwords with a strong, salted algorithm. Use the .NET Data Protection API for
  tokens/cookies with a protected key ring.

## A03 — Injection
- **Parameterize all database access** (EF Core / parameterized T-SQL). Never
  concatenate untrusted input into SQL, shell, or dynamic code.
- Prevent XSS: rely on Angular's automatic sanitization; avoid `[innerHTML]` with
  dynamic data (sanitize via DOMPurify if unavoidable); never use `eval()` /
  `new Function()` / dynamic `setTimeout`.
- Validate and encode all output for its context.

## A04 — Insecure Design
- Threat-model new features; fail securely; enforce business rules server-side.
- Apply **rate limiting / throttling** on auth and public endpoints.

## A05 — Security Misconfiguration
- No default/weak credentials; disable `sa`, prefer Windows/AD auth for SQL Server.
- Set security headers (CSP `default-src 'self'`, `X-Content-Type-Options: nosniff`,
  frame-ancestors/`X-Frame-Options`, `Referrer-Policy`).
- Configure **CORS** with an explicit allow-list — never `AllowAnyOrigin` with
  credentials. Return generic errors; never expose stack traces in production.

## A06 — Vulnerable & Outdated Components
- Keep frameworks/dependencies current; run `npm audit` / `dotnet list package
  --vulnerable`. Treat third-party libraries as untrusted until reviewed.

## A07 — Identification & Authentication Failures
- Use **AD/Entra SSO**; do not roll custom auth or use the ROPC password grant.
- Short-lived tokens + refresh; store session/tokens in **HttpOnly, Secure, SameSite**
  cookies. **Never** store JWTs/refresh tokens/PII in `localStorage`/`sessionStorage`.

## A08 — Software & Data Integrity
- Keep antiforgery/**CSRF** protection enabled for cookie-based flows (matching
  frontend/backend header names). Validate integrity of external inputs and uploads.

## A09 — Logging & Monitoring Failures
- Use structured logging; **never log secrets, tokens, passwords, or PII**.
- Audit administrative actions, role changes, and authentication events. Log failures
  centrally for detection/response.

## A10 — Server-Side Request Forgery (SSRF)
- Do not fetch attacker-controlled URLs server-side; use allow-lists for outbound
  calls and validate/normalize any user-supplied host/URL.

## Secrets
- **No secrets, keys, or connection strings in source** (any file). Use environment
  config / User Secrets (dev) / a secure store (Key Vault or protected config) in
  production. Flag any hardcoded secret you encounter.

All comments and commit messages in **English**.
