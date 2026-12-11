# RC4 – Events, Transactions & Notifications

Exact DUB dependency: vibe-d 0.10.7. No fallback. Public release availability and D build have not been verified.

## Upgrade
Back up the database. Apply migration 005 as schema owner using the existing migration procedure. Re-run `scripts/postgres-runtime-grants.sql` as owner before starting with `NEKO_PG_SKIP_MIGRATIONS=1`. Keep the runtime account separate. SQLite retains session-only messages; the persistent notification API reports `enabled:false`.

## Transaction and dispatch
PostgreSQL CRM creation writes the customer, the integration event (including the authenticated actor), and a business audit entry with the server-generated correlation ID in one transaction. Existing HTTP attempt/result logs remain separate. Only this creation flow is atomic; the policy check precedes the transaction and other operations are unchanged.

The local bus writes a receipt and one generic notification to the creator in the same dispatcher transaction. Older events without actor still get a receipt but no notification. The notification contains no customer name, identifier, or organizational data. It is a historical acknowledgement rather than a live resource link. The user ID must not be reused for a different identity. No external delivery effects are supported.

Set `NEKO_OUTBOX_WORKER=1` to enable the experimental five-second vibe timer, using a separate synchronous PostgreSQL connection. It rotates through up to eight tenants per tick and processes at most one due event per active tenant. Default is manual dispatch. The timer may block the event loop on SQL, and reconnect/pooling/multi-instance validation remain outstanding. Failed events after five attempts are listed (max 100) and can be requeued by an administrator of the current tenant. No event payload is exposed by this API. Retry does not create another event ID.

## API
- GET /api/v1/notifications: authenticated personal inbox (50 latest), total unread count, enabled flag. Polling reads intentionally excluded from HTTP audit to avoid excessive logs.
- POST /api/v1/notifications/read: {"ids":["event-id"]}; at most 50; idempotent, updates only authenticated tenant and recipient. Mark displayed items only; older unread messages are not paginated yet.
- GET /api/v1/events/failed: tenant-admin-only failed queue metadata.
- POST /api/v1/events/retry: {"id":"event-id"}; tenant-admin-only, resets failed unpublished event for immediate processing.

Tabler header polls every 15 seconds while visible; no WebSocket or e-mail. DE/EN templates are rendered in the browser. Session messages remain separate and transient. PostgreSQL RLS adds tenant protection; per-user inbox isolation is enforced in bound SQL predicates, not RLS. No optimistic locking yet: CRM only supports creation and listing. No production release. 

## Verification
`node --check web/app.js`, `python3 tests/manifest.py`, `python3 tests/audit_sql.py` can run without D. `tests/notifications.py` needs the running disposable app; `tests/notifications.sql` needs migrated disposable PostgreSQL. D, PostgreSQL and Docker execution still required before release. 
