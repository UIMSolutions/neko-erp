# Module & Event Engine v0.9

PostgreSQL only: tenant-specific CRM activation and durable event processing. Core, IAM and audit cannot be disabled. SQLite retains existing behavior. Registration is static and dependency-ordered; no dynamic loading. ModuleManifest is an SDK draft, not yet consumed by the registry. Existing menu entries may remain visible when CRM is disabled; server use cases enforce the switch.

CRM creation inserts business data and `crm.customer.created.v1` (ID and organization only) in the same PostgreSQL transaction. The local EventBus routes typed integration events to a receipt handler. `POST /api/v1/events/dispatch` (authenticated tenant administrator, modules.read) attempts one due event for the current tenant. `processed=true` means an attempt, not delivery success. A savepoint rolls back transactional handler effects on error; retry after 30 seconds, terminal failure after five failed attempts. Receipt insertion is idempotent. Handler effects must use the same connection and must not perform external I/O or yield. No external broker or autonomous worker yet; no requeue API. Already queued events remain eligible after module disable. Audit is still not atomic with the business transaction. No multi-instance support or transaction-scoped authorization guarantee.

`GET /api/v1/modules` adds dependencies, enabled and configurable. `POST /api/v1/modules` accepts `{ "id":"crm", "enabled":false }` for tenant administrators. Existing data are preserved. No new IAM permissions required. Both new POST routes are audited. PostgreSQL migration 003 adds module settings, retry fields and event receipts. Back up before upgrading.

SDK draft: `ModuleManifest` defines metadata for translations, navigation, help, permissions and event types; automatic registration and validation of these contributions are future work.

Tests: `dub test`, existing HTTP tests, and `psql "$NEKO_PG_DSN" -v ON_ERROR_STOP=1 -f tests/events.sql` against a disposable migrated database. D and PostgreSQL runtime not verified in the authoring environment.
