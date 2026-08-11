1) Prompt avaliação:

Está é uma aplicação com o objetivo de gerenciar inicialmente os custos de da Azure mas deve estar preparada para multi cloud. As ideias iniciais do projeto estão nos arquivos .md. Por enquanto, utilize apenas estes arquivos como diretriz do projeto. Ele vai ser implementado em módulos , somando recursos ao sistema sem impactos no que já está funcionando. Sua primeira tarefa é avaliar este plano. Sua segunda tarefa e verificar a estrutura do banco que foi criado pensando em EF e export so schema , verificar rotina python de export (ambas na pasta Data) e compare com os arquivos de export no padrão Focus presente na pasta Exports. Verifique se tudo está alinhado (banco x python x exports). Se tiver algo a melhora, sugira.

fix(data): repair Módulo 0/1 foundation - SQL objects, CostFact fields, ingestion bugs

Módulo 0 (SQL Server / EF Core):
- Wire the 5 missing SQL programmability objects (fn_ExtractResourceGroup,
  usp_MergeStagingToFact, and 3 views) into the InitialCreate migration via
  migrationBuilder.Sql(SqlResource.Read(...)); they were never actually
  deployed before.
- Wrap CREATE OR ALTER VIEW/PROCEDURE/FUNCTION statements in EXEC(N'...')
  dynamic SQL, since dotnet ef migrations script --idempotent nests each
  Sql() call in an IF/BEGIN block, violating the T-SQL rule that these
  statements must be the first in a batch (error 111).
- Add ProviderName and CommitmentDiscountCategory to CostFact (entity,
  configuration, migration, model snapshot, usp_MergeStagingToFact) for
  multi-cloud readiness and future Reservations (Módulo 6) support.
- Regenerate schema.sql from the corrected migrations.

Módulo 1 (Python ingestion):
- Fix parse_export_bytes to gzip-decompress real FOCUS exports (.csv.gz)
  before parsing; previously failed on 100% of real Azure exports.
- Fix BillingPeriod extraction to use manifest.runInfo.startDate with a
  path-based fallback, since real manifests don't have a top-level
  billingPeriod/dateRange field.

Docs:
- Add Docs/TestPlan_phase1.md with the full Phase 1 test procedure,
  including the first real Blob Storage ingestion test.
- Update Docs/Implementação_por_modulos.md (Módulo 0/1 status, fixes
  applied, DoD checklist, artifact references).
