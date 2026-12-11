# Dev2.5 – Stabilization & Release Gates

Schema stays at 040; no additional migration. vibe-d remains pinned to 0.10.7.

## Reconciliation
Run `PGDATABASE=neko bash scripts/inventory-consistency.sh` with explicitly configured PostgreSQL migration-owner credentials (not the runtime role). The read-only single-statement full outer join checks missing, orphaned, negative and differing balances across every tenant, including zero balances. RLS filtering is disabled for this check or the query fails. Only the mismatch count is reported. No automatic repair. Large journals require a full scan; schedule in an appropriate maintenance window. Investigate discrepancies, preserve evidence and backups before any operator-approved repair. Restore drill checks both source and restored databases; source must be quiescent for reliable count comparisons.

## Mandatory release gates (not a production approval)
- Portable SQL, frontend, manifest and SQLite restore tests pass.
- DUB resolves exactly vibe-d 0.10.7; native D build and unit tests pass.
- PostgreSQL fresh installation and upgrade through 040 pass; owner and restricted-role HTTP integration pass.
- Concurrent stock posting, idempotency, RLS and guard tests pass on real PostgreSQL.
- Reconciliation reports zero discrepancies and PostgreSQL backup/restore drill passes.
- Browser workflow and security review are manually signed off; operational migration/rollback procedure verified.

CI includes reconciliation and the existing native tests. A green portable suite alone does not satisfy these gates. Dev3 remains deferred until the outstanding checks are completed.
