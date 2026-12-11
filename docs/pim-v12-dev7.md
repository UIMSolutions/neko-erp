# PIM v1.2 Dev7 – Lifecycle foundation

Migration 019 defaults existing products to active and snapshots their current state. Future inserts and updates capture a versioned snapshot transactionally. Allowed transitions: active → inactive; inactive → active or archived; archived → inactive. Archived central names and types cannot be changed. Base unit, number, organization and identity are immutable after creation (including products with no dependent records). The existing update permission controls lifecycle; no separate permission yet. Omitted status preserves the current status. Global search uses authorized product listing, including archived products, and navigates to the product page rather than an individual record.

History is PostgreSQL-only; no history API, retention policy or tamper-proof guarantee. Runtime INSERT on history is needed for the invoker trigger. Related categories, variants, suppliers and prices are not lifecycle-locked. Future sales/purchase must check active status. No CSV product import/export or new integration events in this increment. Existing audit behavior retained. Back up before migration and reapply runtime grants.

Portable SQL and manifest/JS/backup checks passed locally. D compiler, dub, PostgreSQL and HTTP runtime unavailable; PG trigger test added to CI but not executed. Exact vibe.d 0.10.7 pin retained, resolution unverified.
