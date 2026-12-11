# RC2 – Persistence & Security Hardening

Development candidate, not production ready. Back up the database before upgrading.

## PostgreSQL
Migration 004 enables RLS on records, crm_customers, audit_events, neko_outbox,
neko_event_receipts and neko_module_disabled. Each repository sets a transaction-local
`neko.tenant_id` before executing its parameterized query. For the global tenant catalog,
which historically uses an empty tenant column, the IAM adapter uses the internal
`@catalog` context. This context is not a tenant identifier accepted by IAM.

RLS is effective for non-owner roles without BYPASSRLS. The existing owner-based development
configuration still bypasses RLS. The runtime role is trusted to set the context; RLS is
not a defense against arbitrary SQL execution or compromised application credentials.

1. Run the application once with the schema owner DSN to apply migration 004; stop it.
2. In psql as administrator, create a fresh role: `CREATE ROLE neko_runtime LOGIN;`
   Set its password interactively using `\password neko_runtime`. Do not grant membership
   in privileged roles. Run `scripts/postgres-runtime-grants.sql` as schema owner/admin.
3. Set `NEKO_PG_DSN` to the runtime role's DSN (use .pgpass), and
   `NEKO_PG_SKIP_MIGRATIONS=1`. Start the application. The schema version is checked.
   Alternatively `NEKO_PG_MIGRATION_DSN` can supply separate migration credentials,
   but keeping owner credentials outside the running application is preferred.
4. Check RLS with `tests/rls.sql` on a disposable migrated database as administrator.
   Run HTTP integration tests with the restricted runtime role on a fresh test database.

The global catalog is still accessible by the trusted runtime role through its dedicated
context. No connection pool or per-request transaction isolation is provided. The existing
single synchronous connection and single-instance restrictions remain. Do not expose publicly.

## Login limiter
Fixed 60-second windows, five attempts per tenant/user pair, 60 attempts globally,
maximum 4096 account buckets. Uses monotonic elapsed time. Counts successful and failed
parsed login attempts before password verification; HTTP 429 + Retry-After: 60 when blocked.
State resets on restart; no distributed/IP-based limit. A global limit can be abused to deny
service to other users. Malformed requests and audit writes are not bounded by this limiter.
Use a reverse proxy with request body limits and independent rate limits before any public use.

## Validation
D unit tests cover account limits, reset and global limits. SQL tests cover missing context,
read isolation, cross-tenant insertion and context switching. Neither D nor PostgreSQL
execution was available during packaging. Existing SQLite tests and static syntax checks only.
