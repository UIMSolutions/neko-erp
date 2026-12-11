# Operations / Betrieb (local development only)

## Native build
Install `ldc dub libssl-dev libsqlite3-dev libsodium-dev libpq-dev` on Ubuntu. Run `dub test --compiler=ldc2` and `dub build --compiler=ldc2`. Set `NEKO_ADMIN_PASSWORD` (at least 12 bytes) and `NEKO_DB` to a private path. Run `./neko-erp`. Default bind is 127.0.0.1. `NEKO_BIND` overrides the address, intended for container networking only; do not expose publicly.

## Container development
Set `NEKO_POSTGRES_PASSWORD` and `NEKO_ADMIN_PASSWORD` securely in the shell. Set `NEKO_PG_DSN` to a libpq connection string using `host=postgres dbname=neko user=neko` and the matching database password (properly escaped for libpq). Then run `docker compose -f compose.yaml -f compose.app.yaml up --build --wait`. Host port 8080 binds to loopback. Environment variables are visible to privileged container operators; use a secret manager in future production work. Do not commit credentials. PostgreSQL uses the existing development superuser; RLS is not enabled. The app runs as UID 10001, with dropped capabilities in Compose.

## Health
`GET /health` checks HTTP liveness; `GET /ready` checks PostgreSQL connectivity or IAM SQLite reads. It is not a full consistency or migration check. Both return fixed JSON without credentials. A database failure returns 503 on readiness.

## Validation
Run `python3 tests/audit_sql.py`, `node --check web/app.js`, `dub test`, `dub build`, and `bash scripts/integration.sh` with disposable credentials and database. The script starts its own server on port 8080; ensure that port is free. For PostgreSQL use a fresh disposable database and set `NEKO_PG_DSN`; run SQL tests with `psql -v ON_ERROR_STOP=1`. CI includes these checks and Docker build. CI has not yet been executed.

## Recovery
Back up the DB before any upgrade. Use SQLite backup API or stop the app before copying a SQLite database; PostgreSQL use pg_dump and test restoration separately. No schema change from v0.9. Sessions and transient notifications are lost on restart. Outbox dispatch remains manual. Never use development test scripts against live data.
