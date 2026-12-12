# Inventory v1.5 Dev3 Final – technical CI baseline

Date: 2026-12-12. GitHub Actions run 48976615098, checked-out commit `e07854217df29389d31a4a2d00975779eeff1acb`.
Evidence: supplied `logs_132404788208.zip` (SHA-256: b20b7409144b5d11a0f786f29b471c6e0f963679644f52ffbfd4277517778e4f).

The supplied CI log shows successful execution of portable regression tests, resolved vibe-d 0.10.7 verification, D unit tests (29 modules), native build, SQLite and PostgreSQL HTTP integration, PostgreSQL SQL tests and pool test, Docker build, restricted runtime integration, historical inventory upgrade, consistency checks, backup/restore and container readiness/security checks. The receipt inventory tests are PostgreSQL-only and are explicitly skipped in the SQLite run. They passed both the PostgreSQL owner and restricted-runtime runs, including multi-line posting, target and permission checks, replay conflict, tenant scope, cancellation, native replay, second-line rollback, failed status and retry checks.

Container readiness initially reported a connection reset, then returned ready and passed HTTP security/health checks. The job reports a Node.js 20 deprecation warning for checkout/upload-artifact v4.

Schema 041; exact vibe-d 0.10.7. This archive is a documentation-only repack of the supplied Dev3 source archive. The CI evidence refers to the checked-out commit above; the log alone cannot prove byte identity with the original uploaded source archive. No independent native CI rerun of the repack is claimed. Application, migrations, tests, configuration and internal version markers are unchanged. Manual browser review, security assessment and operational production approval remain outstanding. Historical receipts are not automatically backfilled. Reapply runtime grants after migration 041.
