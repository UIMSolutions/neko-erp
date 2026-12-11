# RC6 – Advanced Platform Services

Exact vibe-d dependency remains 0.10.7. Build availability and D/PG runtime are not verified.

## Upgrade
Back up PostgreSQL. Apply migration 006 with the migration owner (normal startup with migration DSN, or owner startup in isolated maintenance mode), then re-run scripts/postgres-runtime-grants.sql as owner. Restart with restricted runtime DSN and NEKO_PG_SKIP_MIGRATIONS=1. SQLite supports the profile view but no server preferences/inbox persistence.

## Preferences
GET/POST /api/v1/preferences. POST accepts language (de/en), theme (light/dark), polling (boolean). Identity comes from session only. Stored per tenant and username; no arbitrary target user. Profile changes persist; header language/theme switches are temporary browser overrides, not server writes. Turning polling off does not disable event delivery; manual refresh remains. Defaults de/light/true. Concurrent edits are last-write-wins. No password/profile identity change or session revocation UI yet.

## Inbox
GET /api/v1/notifications?before=<event-id> returns up to 50 records with stable ordering on created_at,event_id; cursor is looked up only in current tenant/recipient. Unknown cursor returns no rows. POST notifications/read marks up to 50 IDs. Header polls every 15 seconds if enabled and visible; background notification GET does not renew idle timeout. Manual inbox reads likewise do not renew it; marking read does. Other authenticated API calls renew timeout as before. No WebSockets yet.

## Validation
node --check web/app.js; python3 tests/manifest.py; python3 tests/audit_sql.py. Integration tests preferences.py and preferences.sql are wired into CI; run only on disposable installations. RLS is effective only with a restricted role. No runtime validation in this environment. Further work: persistent sessions, WebSockets, generic providers, dashboards, optimistic locking and complete security validation.
