# Dev2 technical CI baseline — 2026-12-12

The supplied GitHub Actions log archive `logs_132338372329.zip` confirms successful completion through container readiness, HTTP security and job cleanup. This package preserves RC13 application code, web assets, migrations, Dockerfile, and test/CI configuration byte-for-byte; only release documentation is changed. Runtime version labels intentionally remain RC13 to match the tested baseline. No claim is made that this repackaged archive itself was executed on GitHub.

## Evidence
- RC13 source archive SHA-256: `08130e522d0a0adbfe274fc9fb536d3cb0acf7ea3d7f181f230f3b9eeabc4bde`
- Supplied CI log archive SHA-256: `bd637d3c8292e779a7d112ac3069ea672f25259fd7861000e066fc033930fb64`
- Step 7: `Resolved vibe-d 0.10.7 verified`.
- Step 9: `29 modules passed unittests`.
- Steps 11–14: SQLite/PostgreSQL integration, SQL/RLS and pool checks completed.
- Step 15: Docker build completed, including dynamic library check.
- Step 16: restricted runtime integration and concurrent stock debit test passed; inventory HTTP integration passed.
- Step 17: historical upgrade and D migration runner checks passed, including expected rejection of negative legacy data.
- Step 18: inventory consistency and PostgreSQL backup/restore passed.
- Step 19: initial connection reset followed by `{"status":"ready"}HTTP security headers and health passed`; job proceeded to cleanup without reported failure.

The initial container reset does not establish a root cause for the earlier RC12 failure. Node.js 20 deprecation warning for checkout/upload-artifact remains a maintenance item.

## Release boundaries
Schema 040, exact vibe-d 0.10.7, no changes to business logic or interfaces. The evidence supports technical CI validation, not production approval. Browser workflow, manual security review and operational migration/rollback sign-off remain outstanding per `inventory-v15-dev2.5.md` and `release-gates.md`. Dev3 is not part of this package.
