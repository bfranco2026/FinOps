feat(ingestion): process all manifests per run, add operational logs, and standardize setup

Updates the collector to scan all manifest.json files under the prefix configured in AZURE_EXPORT_DIRECTORY, in date order, processing multiple subscriptions in a single execution.
Keeps idempotency by BlobPath and merge flow, skipping already ingested blobs.
Adds observability logs per manifest and per execution:
manifests with/without parts
total blobs, processed, skipped, and failed
total rows loaded
execution duration
Enables automatic .env loading from the collector local directory.
Adjusts requirements to remove the Phase 1 installation blocker, leaving Cost Management API dependency as optional/manual.
Updates operational and test documentation to reflect:
correct Python/venv/.env setup
single-run ingestion of all subscriptions when using AZURE_EXPORT_DIRECTORY=exports
per-subdirectory strategy when isolating a single subscription

feat: split operational docs by module and improve ingestion reliability/logging

Added dedicated module guides to remove mixed README content:
Module 1 production runbook for collector operations and scheduling
Module 1 CLI test scenarios with validation queries
Module 0 production database deployment procedures
Added run_collect.ps1 to standardize production execution:
uses local .venv Python directly
writes timestamped logs
returns proper exit codes for scheduler monitoring
Improved collector log readability:
reduced Azure SDK noise by default
added concise per-blob error reporting at end of run
kept optional verbose mode via AZURE_SDK_VERBOSE=1
Fixed merge robustness for duplicate source hashes:
deduplicates source rows by RowHash before MERGE
prevents UX_CostFact_RowHash conflicts during ingestion
Regenerated idempotent schema artifact from EF migrations to include latest SQL changes