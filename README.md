# Neko ERP v1.5 Dev4.5 – local setup and inventory overview (candidate)

See [local Podman/Docker setup](docs/local-containers.md). Current schema: 046 ([CRM events](docs/marketing.md)), following 045 ([file storage](docs/files.md)). Native validation pending.

# Inventory Dev3 – Purchase Receipt Integration (candidate)

New asynchronous receipt-to-stock integration; schema 041. Native CI pending. See [Dev3 notes](docs/inventory-v15-dev3.md).

# Neko ERP v1.5 Dev2 — Technical CI baseline

Technical CI baseline: RC13 passed the native CI chain on 2026-12-12. NOT production-ready; manual release gates remain open. See [CI evidence](docs/inventory-v15-dev2-final.md). See [release gates](docs/release-gates.md) and [operations](docs/operations.md). Docker and CI definitions are supplied but have not been executed in the authoring environment. Dev2 historical baseline schema: 040. The Dev3 candidate requires schema 041. Earlier sections below are historical notes, not the current feature matrix.

D/vibe.d modular monolith, Tabler 1.4.0, German/English, SQLite IAM and libsodium Argon2id. Development prototype, not production-ready.

## RC3

Exact DUB dependency: `vibe-d: 0.10.7`. Availability and compatibility are not verified; no fallback is configured. See [RC3 module services](docs/module-sdk-rc3.md).

## Start (Linux)
Install DMD or LDC, DUB, OpenSSL development libraries, `libsqlite3-dev`, `libsodium-dev` (Debian/Ubuntu package names). Use a private working directory and restrict DB access:

```bash
umask 077
read -rsp 'Initial admin password: ' NEKO_ADMIN_PASSWORD; echo
export NEKO_ADMIN_PASSWORD
export NEKO_DB="$PWD/neko.sqlite3"
dub run
```

Open http://127.0.0.1:8080. Initial tenant `system`, username `admin`, password from environment (minimum 12 bytes). Bootstrap runs only for an empty database. Existing users/passwords are not reset on restart. The server binds to loopback. Keep the database private and backed up; do not expose it over HTTP. Tabler CSS uses a CDN.

## Usage
System admin: create tenant with its own initial admin password, or update name/status by unchecking Create. Log out and log into that tenant using its ID and admin account. Create organizational units with optional parent, then custom roles and users. Assign multiple roles and one optional organization. To update an existing user, submit its ID, all intended roles/status/organization; leave password blank to retain it. To update a role, submit its ID and complete intended permission set. Tenant and org deactivation are soft status changes, no hard delete. Inactive organizations and their descendants deny CRM resource access; inactive membership denies own/subtree grants, not explicit tenant-wide grants or login. System tenant and initial admin cannot be disabled. Tenant management and IAM write permissions are reserved for built-in admin roles. Permissions are additive per action and scope; CRM now enforces organization-level policies in its use cases.

## Architecture
Domain models and application ports are independent of SQLite, libsodium and vibe.d. SqliteIdentity implements the store with parameterized SQL, tenant-scoped keys and atomic tenant bootstrap. It stores JSON records in a keyed table; normalized relational schema and PostgreSQL are future steps. ArgonCredentials calls libsodium's Argon2id API (3 iterations, 64 MiB, generated salt, encoded PHC string) and OS-backed random tokens. Sessions are memory-only and expire after eight hours; effective permissions are recalculated per request. Tenant context is derived from the session, never a request-body tenant for ordinary resources. CRM uses persistent SQLite storage with tenant and organization predicates. Existing v0.2 memory data cannot be migrated automatically.

## Validation
`dub test`, then on a disposable fresh instance `python3 tests/smoke.py` (same password environment as server). Smoke test covers cross-tenant access, roles, organization cycles, reserved permissions and tenant deactivation. It creates persistent test records. Restart server and log in to verify persistence manually. JavaScript syntax and archive checks performed; D build and HTTP smoke tests not executed in authoring environment (no D compiler/DUB).

## Limitations
No production deployment: missing rate limiting, TLS, audit trail, MFA, SSO, session cleanup, password recovery, safe delegated IAM write operations, generalized organization-level ACLs outside CRM, user/role delete, migration framework, concurrent multi-process support and comprehensive integration tests. Argon2id and SQLite calls are synchronous; use bounded worker execution before public deployment. UI update forms require complete role assignments, not partial patches. No in-session tenant switch; re-login required. Help, search, notifications, theme and language selection retained from v0.2; notifications are transient. SQLite replaces the previously planned PostgreSQL only as the initial development adapter.

## v0.4 access policies
- Role scope: `own`, `subtree`, `tenant`. Scope applies to CRM resource actions only. IAM, organization catalog and module permissions remain tenant-wide; hierarchy writes are admin-only, including legacy custom roles.
- Each grant must match both action and scope on the same role. Unknown/inactive/cyclic resource hierarchy is denied even for admins. Unassigned resources require tenant scope. Scoped roles require an active subject hierarchy.
- Existing SQLite role JSON without scope defaults to `own`; built-in admin always has tenant scope. Review existing roles after upgrading; back up the DB first. No database schema change.
- POST roles now requires `scope`; POST customers requires `organization` (empty string for unassigned). GET customer-organizations returns authorized creation targets. CRM list and global search are filtered server-side. CRM data was in memory in v0.4; v0.5 persists new records.
- Role changes and organization hierarchy changes affect the next request. No explicit deny grants, no per-assignment scope, no multiple organizational memberships.
- D policy unit tests and expanded HTTP smoke tests are supplied but not executed (no D toolchain).

## v0.5 shared authorization
- Shared AuthorizationPort returns an action-specific, request-local AccessFilter. Tenant mismatch, missing permission and organization outside allowlist deny access. Do not cache across requests or accept filters from clients.
- CRM is the first consumer; other modules can use the same port. IAM administration continues to use tenant-wide guards. No general policy DSL, ReBAC, explicit deny rules or audit log yet.
- CRM repository now uses SQLite with bound tenant and organization predicates and an index. One query per authorized organization; no unrestricted query for list. Application rechecks returned organization as defense in depth.
- Back up existing DB before upgrade; table and index are created at startup. Existing v0.4 in-memory CRM records cannot be recovered from the DB. Do not run multiple server instances against the same DB; policy snapshot and writes are not transactionally coupled across processes.
- D build and HTTP tests remain unexecuted.

## v0.6 Advanced Authorization

Admin-only GET/POST `/api/v1/grants` and `/api/v1/relationships` (CRM). New entries are tenant-scoped JSON records in the existing SQLite `records` table; no schema migration is necessary. Back up the DB before upgrading. Existing roles continue to work. A grant is an additional assignment, not a replacement of existing roles. To restrict an existing unconditional assignment, remove that role from the user's legacy role list or add a deny. Existing user editor requires at least one base role. Use a minimal base role when all CRM rights should be time-limited.

Grant JSON: `{"id":"g1","user":"tester","role":"read","scope":"relation","organization":"assignee","effect":"allow","starts":0,"ends":0}`. Starts/ends are UTC Unix seconds, start inclusive/end exclusive; zero end means no expiry. For own/subtree the optional organization overrides the user's default organization; for tenant it must be empty; for relation it specifies owner/assignee/viewer. Relation scope applies only to customer read, not create. Deny overrides all matching allows including administrator CRM access. Grants may be updated by ID; expire a grant to revoke it. Relationship JSON: `{"id":"r1","user":"tester","resource":"customer-uuid","kind":"assignee","active":true}`. Admin sets these explicitly; owner is a relationship label, not auto-created ownership. Relationship writes require a currently visible customer in the same tenant. Deactivate using the same ID. No graph traversal or inheritance across relationships. The UI lists grants and relationships and allows upsert by ID. Scope applies to CRM only; IAM remains tenant-wide. SQL selects authorized orgs and related IDs with tenant predicates; explicit record denies and active-org checks are additionally applied in repository and use case, not entirely in SQL. No multi-process transactional guarantee or performance benchmark. No build verification in authoring environment.

## v0.7 – Audit & Compliance (development prototype)

The new Audit module records attempts and HTTP results for registered `/api/v1` routes, including login, logout, IAM mutations and CRM. Successful login also produces a verified tenant event. Unauthenticated events are stored in the system tenant; claimed tenant and user names are intentionally not logged. The correlation ID is generated by the server and returned as `X-Request-ID`. No request bodies, passwords, bearer tokens or password hashes are logged. This is endpoint-level auditing, not a per-record authorization decision log or a before/after change history.

The Tabler navigation includes Audit & Security in German and English. `GET /api/v1/audit?limit=100&before=0` requires `audit.events.read` and reads only the current authenticated tenant. The protected administrator role gains this permission automatically; it can also be explicitly granted to custom roles. Results are ordered by descending sequence; pass the last sequence as `before` to retrieve older rows. Limit: 1–200. Reading audit records itself creates audit events. The first page may include its own attempt event.

SQLite creates `audit_events`, an index and UPDATE/DELETE prevention triggers at startup. These are application-level append-only safeguards, not cryptographic or privileged database tamper resistance. Back up the existing database before upgrading. No migration of old events is possible. There is no retention/deletion workflow yet; define a retention policy before production use.

If writing an attempt fails, the request returns 503 without invoking its handler. If writing the result fails after the operation, a correlation ID is written to stderr; a pending event can remain. Audit and business writes are not atomic. This is not a compliance certification. Failed login attempts are stored without claimed identity, and no IP addresses are collected. No rate limiting or audit capacity limits are implemented. The service remains intended for local development.

Tests: `python3 tests/audit_sql.py` exercises schema SQL extracted from the D adapter; `python3 tests/audit.py` requires a running disposable server and NEKO_ADMIN_PASSWORD. `dub test` requires a D toolchain. JavaScript and Python syntax and the SQL test were checked; D build and HTTP tests were not run.

## v0.9 – Module & Event Engine

See [Module and event engine](docs/modules-events.md). PostgreSQL migration 003 runs on startup. The modules page supports tenant-local CRM activation and manual event dispatch for administrators. SQLite remains unchanged. This is an uncompiled development prototype.

## v1.0 RC2
See [Security hardening](docs/security-rc2.md) for migration 004, restricted PostgreSQL
runtime roles, transaction-local context and login throttling. Owner-mode development
connections bypass RLS. Connection pooling and production validation remain open.

## RC4 – Event, Transaction & Notification Engine

See [RC4 documentation](docs/events-notifications-rc4.md). PostgreSQL migration 005 adds personal notifications and indexes. Reapply runtime grants after migrating. Enable the experimental timer with `NEKO_OUTBOX_WORKER=1`; default manual dispatch. The Tabler header polls authenticated inbox data every 15 seconds. CRM creation, business audit and outbox write share a PostgreSQL transaction. Failed-event administration is available on the module page. vibe.d stays pinned to 0.10.7. Build and database integration remain unverified. SQLite retains the previous session messages. WebSockets and optimistic locking are not implemented.

## RC6 – Infrastructure & Concurrency

See [RC6 infrastructure documentation](docs/infrastructure-rc5.md). `NEKO_PG_POOL_SIZE` selects a thread-affine bounded lazy PostgreSQL pool (default 4, range 1–32). Transactions pin a connection to the current fiber; connections are reset or discarded on return. No automatic replay. Sessions expire after 30 minutes of API inactivity or eight hours absolute. Existing notification polling counts as activity. No new migration. Optimistic locking and persistent sessions remain open. The exact vibe-d 0.10.7 pin is unchanged. Build and live database validation remain outstanding.

## RC6
See [Advanced Platform Services](docs/platform-services-rc6.md) for migration 006, profile preferences, inbox pagination and limitations. Exact vibe.d 0.10.7 retained.

## 1.0 RC7 — validation and recovery

Exact vibe-d 0.10.7 remains mandatory. See `docs/release-gates.md` and `docs/recovery-rc7.md`. CI now includes restricted-runtime HTTP integration, a disposable PostgreSQL restore drill, and a container runtime smoke test. Local SQLite backup/restore test: `python3 tests/backup_sqlite.py`. Integration scripts require `NEKO_DISPOSABLE_TEST_DB=1` and must never target production. D/PG/container runtime verification is still pending.

## 1.1 development preview

Business partner classification and optimistic locking: see [docs/business-partners-v11.md](docs/business-partners-v11.md). Kernel release gates remain open.

## v1.1 Dev2
Address and contact management (PostgreSQL): see [documentation](docs/partner-details-v11-dev2.md). Apply migration 008 and runtime grants before startup. The exact vibe-d 0.10.7 pin remains unchanged.

## v1.1 Dev3
Supplementary partner roles and directed business links (PostgreSQL migration 009); see [documentation](docs/partner-relations-v11-dev3.md).

### 1.1 Dev4 – Financial master data
PostgreSQL migration 010, per-category bank/tax/payment-term permissions, versioned updates and atomic business audit. See [financial master data](docs/partner-finance-v11-dev4.md). Development only; no real financial data until security and runtime validation are complete.

### v1.1 Dev5 – Number Range Foundation
PostgreSQL creates immutable tenant-local BP numbers atomically with CRM creation.
See [number range design and migration](docs/master-data-v11-dev5.md). vibe.d remains pinned to 0.10.7.

## v1.1 Dev6 – Custom fields
See [Custom fields](docs/custom-fields-v11-dev6.md) for migration 012, API and limitations.

## v1.1 Dev7 – Data Exchange
See [CSV exchange](docs/data-exchange-v11-dev7.md). No schema migration beyond 012. Development only; runtime checks remain outstanding.

## Dev8 – Partner lifecycle
See [Lifecycle](docs/partner-lifecycle-v11-dev8.md). PostgreSQL migration 013 required.

## v1.2 Dev1
Product master foundation: PostgreSQL migration 014, independent PIM permissions, organization-scoped list and write, ART-number allocation and business audit in a single transaction, CAS updates and bilingual UI. See [PIM](docs/pim-v12-dev1.md).

## PIM Dev2
See [category documentation](docs/pim-v12-dev2.md). Migration 015 required.

## v1.2 Dev3

Exact rational unit conversion and a fixed dimensional catalog; see `docs/pim-v12-dev3.md`. No schema migration.

## v1.2 Dev4
Variant foundation: see [PIM Dev4](docs/pim-v12-dev4.md).

## v1.2 Dev5
Supplier product foundation: see [documentation](docs/pim-v12-dev5.md). Migration 017.

Price management foundation: see [documentation](docs/pim-v12-dev6.md). Migration 018.

### PIM v1.2 Dev7
See [Lifecycle foundation](docs/pim-v12-dev7.md).

## v1.3 Dev1
Sales order foundation: see [design and limitations](docs/sales-v13-dev1.md).

See [Sales lifecycle Dev2](docs/sales-v13-dev2.md).

### v1.3 Dev3
Quotation foundation: see [documentation](docs/sales-v13-dev3.md). Migration 022; refresh runtime grants.

See [quotation lifecycle and conversion](docs/sales-v13-dev3.1.md) for migration 023 and limitations.

Dev4: standalone tax/discount preview, see docs/sales-v13-dev4.md.

## v1.3 Dev4.1

Effective-dated tax registry and document calculation domain: see [documentation](docs/sales-v13-dev4.1.md).

Optional sales tax and discount snapshots: [Dev4.2](docs/sales-v13-dev4.2.md).

See [Delivery Foundation](docs/sales-v13-dev6.md).

## v1.3 Dev6.1

See [Delivery lifecycle](docs/sales-v13-dev6.1.md). Schema 028, controlled shipment confirmation and cancellation, internal delivery notes.

- [Purchase Order Foundation (v1.4 Dev1)](docs/purchase-v14-dev1.md)

- [Purchase lifecycle (v1.4 Dev2)](docs/purchase-v14-dev2.md)

- [Purchase requisitions (v1.4 Dev3)](docs/purchase-v14-dev3.md)

- [Requisition-to-order conversion (v1.4 Dev3.1)](docs/purchase-v14-dev3.1.md)

- [Purchase RFQ foundation](docs/purchase-v14-dev4.md)

- [Purchase Dev4.1 – supplier quotations](docs/purchase-v14-dev4.1.md)

- [Purchase Dev4.2 – supplier award and order conversion](docs/purchase-v14-dev4.2.md)

## Purchase reporting (Dev7)

See [Purchase integration and reporting](docs/purchase-v14-dev7.md). Schema remains 036.

## Inventory Dev2.5
See [release criteria](docs/inventory-v15-dev2.5.md). Native validation is pending; not production approved.

## Inventory Dev2 RC1

Run `bash scripts/validate-portable.sh` for portable checks. Native release validation remains pending; see [RC1 validation](docs/inventory-v15-dev2-rc1.md).

## Inventory Dev2 RC2

See [RC2 validation](docs/inventory-v15-dev2-rc2.md). Native tests remain pending.

## Inventory Dev2 RC3
See [RC3 migration runner validation](docs/inventory-v15-dev2-rc3.md). Native execution remains pending.

## Inventory Dev2 RC4
See [CI healthcheck fix](docs/inventory-v15-dev2-rc4.md). Native validation pending.

## Inventory Dev2 RC6
See [compiler identifier fix](docs/inventory-v15-dev2-rc5.md). Native validation pending.


## v1.5 Dev3 Final – technical CI baseline

See [Dev3 Final CI evidence](docs/inventory-v15-dev3-final.md). The application code is unchanged from Dev3. Production approval remains outstanding.

### Offline recovery of system administrator (PostgreSQL, candidate)

Back up the database first. For a single local Compose installation, build the
updated image (`podman compose --env-file neko.env -f compose.yaml -f compose.app.yaml build app`)
and ensure PostgreSQL is running. Stop any additional ERP instances that share
this database. Run `NEKO_CONTAINER_ENGINE=podman bash scripts/reset-system-admin.sh`
(or select `docker`). The script prompts twice without echo, stops the app,
runs the maintenance command, and starts the app only after success.
The command changes only the existing active `system/admin` credential and
writes an audit event atomically. It does not create accounts, change roles,
run migrations or delete data. Access to the container engine and database
credentials is the authorization boundary. Restarting all app instances revokes
in-memory sessions. On failure the app stays stopped. The bootstrap password in
`neko.env` is not rewritten; changing it alone does not reset an existing user.
Native compilation and PostgreSQL integration validation are required before
production use. SQLite recovery is not supported by this command.

### v1.5 Dev4.6.2 – Release validation

For an existing local Compose deployment, run `NEKO_CONTAINER_ENGINE=podman bash scripts/validate-local.sh neko.env` (or use `docker`). This checks readiness, schema history through 044 and inventory consistency without changing data.

The native integration suite now also exercises delivery reservations, insufficient available stock, cancellation, shipment dispatch and the stock journal. Run `scripts/integration.sh` only against a disposable database, never an existing business installation. Native execution and RC1 approval remain pending.
