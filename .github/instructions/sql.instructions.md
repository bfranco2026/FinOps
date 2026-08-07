---
description: 'SQL Server (T-SQL) schema design, implementation and security best practices for the company standard stack (SQL Server + EF Core + .NET on IIS).'
applyTo: '**/*.sql'
---

# SQL Server / T-SQL — Schema, Implementation & Security Instructions

These rules apply to all `.sql` files (schema, migrations `schema.sql`, views, stored
procedures, functions, scripts) and complement `.github/copilot-instructions.md`.
Target: **Microsoft SQL Server**, accessed by an **EF Core / .NET** backend, deployed
on **IIS**. EF Core migrations are the source of truth; a generated `schema.sql` is the
manual-deployment artifact. See also `dotnet-architecture-good-practices.instructions.md` for application-layer considerations.

## Naming Conventions
- Use **PascalCase** for objects (aligns with C#/EF Core); **singular** table names
  (`Customer`, `Order`, `UserRole`) and **do not** use Hungarian prefixes like `tbl`.
- Explicit, named constraints and indexes:
  - Primary key: `PK_Table`
  - Foreign key: `FK_ChildTable_ParentTable`
  - Unique/alternate key: `AK_Table_Column`
  - Check: `CK_Table_Column`
  - Default: `DF_Table_Column`
  - Clustered index: `IXC_Table_Columns` · Non-clustered: `IX_Table_Columns`
- Prefer functional **schemas** as a boundary (e.g., `dbo`, `Identity`, `Audit`) rather
  than dumping everything in `dbo`.
- Always use **schema-qualified** names (`dbo.Customer`, never just `Customer`).

## Data Types
- Prefer modern, ANSI-friendly types: `int`/`bigint`, `decimal(p,s)` for money-like
  values (never `float`/`real` for currency), `datetime2` / `date` / `time`
  (avoid `datetime`, `smalldatetime`), `nvarchar` / `varchar` (avoid `text`/`ntext`),
  `varbinary(max)` (avoid `image`).
- Choose precise lengths (`nvarchar(200)`, not blanket `nvarchar(max)`); reserve
  `MAX` for genuinely large payloads and keep them out of hot read paths.
- Store all datetimes in **UTC** (`datetime2` + `SYSUTCDATETIME()`); convert in the app.
- Use `bit` for booleans, `uniqueidentifier` only when a GUID key is justified
  (prefer sequential surrogate keys for clustered indexes).

## Schema & Integrity Design
- Every table has a **clustered primary key**; choose the clustered key deliberately
  (narrow, static, ever-increasing) since it affects all nonclustered indexes and
  fragmentation.
- Enforce integrity **in the database**: `NOT NULL` where applicable, `FOREIGN KEY`
  constraints, `UNIQUE`, and `CHECK` constraints — do not rely on the app alone.
- Normalize to avoid duplication; denormalize only with a documented performance
  reason.
- Add columns for **auditability** where relevant (`CreatedAtUtc`, `CreatedBy`,
  `ModifiedAtUtc`, `ModifiedBy`, `RowVersion` for optimistic concurrency).

## Indexing
- Index **foreign keys** and columns frequently used in `JOIN`/`WHERE`/`ORDER BY`.
- Keep indexes selective and lean; avoid over-indexing (write/storage cost) and
  redundant/overlapping indexes.
- Use `INCLUDE` columns for covering indexes instead of widening the key.
- Consider **filtered indexes** for sparse/selective predicates.
- Do not add speculative indexes — justify each with a real query pattern.

## T-SQL Implementation
- Terminate every statement with a **semicolon**; write keywords in `UPPERCASE`.
- **Never `SELECT *`** — list columns explicitly (stable contracts, less I/O).
- Always paginate large result sets (`OFFSET/FETCH`); avoid returning unbounded rows.
- In procedures/scripts use `SET NOCOUNT ON;`, wrap multi-statement writes in
  explicit transactions with `TRY/CATCH` and proper `ROLLBACK`, and set an
  appropriate isolation level.
- Prefer set-based operations over cursors/row-by-row loops.
- Make deployment scripts **idempotent/re-runnable** (`IF NOT EXISTS` guards,
  `CREATE OR ALTER` for programmable objects) so `schema.sql` can be applied safely.

## Security (mandatory)
- **Prevent SQL injection**: never build SQL by concatenating user input. Use
  parameterized commands (`sp_executesql` with typed params); the .NET layer must use
  EF Core / parameterized queries. Treat dynamic SQL as high risk and parameterize it.
- **Least privilege**: the application logs in with a dedicated, low-privilege
  account. Grant only what is needed, ideally at the **schema level via roles**
  (`GRANT SELECT, INSERT, UPDATE ON SCHEMA::App TO AppRole`). Never grant `db_owner`,
  `CONTROL SERVER`, or `sysadmin` to app accounts; avoid relying on the `public` role.
- Prefer **Windows / AD (Entra) authentication** over SQL logins; keep `sa` disabled
  and never used by applications.
- **No secrets in `.sql` files**: no plaintext passwords, connection strings, or keys.
  Do not create logins with hardcoded passwords in committed scripts.
- Protect sensitive/PII columns: consider **Always Encrypted** (over Dynamic Data
  Masking where possible), **TDE** for data at rest, and **Row-Level Security** where
  row scoping is required.
- Grant object permissions explicitly through **roles** (RBAC), not to individual
  users; keep permissions auditable and predictable.

## Migrations & Deployment
- Keep EF Core migrations authoritative; regenerate `schema.sql` from them.
- Flag any change that requires **manual validation** (data backfills, type changes,
  non-trivial index rebuilds) directly in the script comments.
- Never include destructive operations (`DROP`, `TRUNCATE`) without an explicit,
  commented justification and safeguards.

## Formatting & Documentation
- Consistent indentation and one clause per line for complex queries.
- Comment non-obvious logic; keep all comments, object descriptions, and commit
  messages in **English**.
