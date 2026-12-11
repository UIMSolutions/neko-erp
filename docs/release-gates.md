# v1.0 RC7 — release gates / Freigabekriterien

RC7 is not a production release. The exact vibe-d 0.10.7 dependency must resolve without fallback. A CI workflow is not evidence that it passed.

| Gate | RC7 evidence / status |
|---|---|
| Exact dependency resolution, D build, D unit tests | Pending CI execution |
| SQLite and PostgreSQL HTTP tests | Pending CI execution |
| Restricted PostgreSQL runtime HTTP tests and RLS | Added CI stage; pending execution |
| Container image and non-root runtime | Added smoke stage; pending execution |
| SQLite backup and restore | Local WAL/rollback/trigger/no-overwrite test passed |
| PostgreSQL backup and restore | Added disposable restore drill; pending execution |
| Authorization and session revocation | Existing tests, pending execution; persistent sessions open |
| Abuse resistance | Local login limiter; request limits and distributed limiter open |
| Concurrency | Synchronous thread-bound pool; optimistic locking and transactional authorization open |
| Audit and events | CRM create atomic on PostgreSQL by design; runtime/crash tests pending; retention/integrity open |
| TLS, browser CSP, self-hosted assets | Open |
| Module SDK and platform services | Partial; WebSockets and generic providers open |
| Observability | Health/readiness and limited logs; metrics open |

Release requires actual recorded successful runs, review of remaining security and operational risks, and a tested recovery procedure. No public production deployment or multi-instance claim.
