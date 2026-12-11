# Dev2 RC3 — actual migration runner validation candidate

Schema 040, exact manifest dependency vibe-d 0.10.7. No business or schema changes.

RC2 exercised historical SQL scripts directly. RC3 additionally builds a standalone test using the production `Postgres.migrate()` and `checkSchema()` methods, seeded with migration history 001–038. The test checks a valid backfill, repeat migration (no-op), rejection of negative legacy stock, transaction rollback including migration history, and preserved journal rows. The Python harness independently checks resulting database state. Direct SQL negative-upgrade validation now requires SQLSTATE 23514, not just a generic psql failure. CI runs both modes against randomly named disposable databases. The HTTP integration runner now emits the disposable server log on failure before removing temporary files.

Portable suite passed locally; see the accompanying log. D compiler, DUB, PostgreSQL and Docker are unavailable locally. Neither the new D test nor the native CI pipeline was executed. No production approval. Dev3 remains deferred. No further release candidate is needed merely to rename an unvalidated build; execute CI and address actual failures.
