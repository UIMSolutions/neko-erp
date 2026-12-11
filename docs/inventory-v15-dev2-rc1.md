# Dev2 RC1 – Native Runtime Validation (pending)

Schema 040, exact manifest dependency vibe-d 0.10.7. No business feature or schema changes.

## Reproduction

Run `bash scripts/validate-portable.sh` from the repository. The native CI workflow `.github/workflows/kernel.yml` runs the same suite, resolves the DUB graph, checks the resolved framework version, builds, runs unit tests and exercises disposable PostgreSQL and HTTP integration. The resolved graph is retained as a CI artifact. Never point integration tests at production databases.

## Evidence for this archive

Portable suite passed (29 SQL scripts, SQLite restore, manifest, frontend tests, shell and Python syntax). D compiler, DUB, PostgreSQL and Docker were not available locally. Native CI has not been executed in this session. The graph verifier was exercised with synthetic input only. Fresh/upgrade database checks, browser workflows and security review require real execution and sign-off; see Dev2.5 release gates. This is a validation candidate, not an approved release. Dev3 remains deferred.
