# Dev5 – Number Range Foundation

PostgreSQL allocates a tenant-local business partner number (BP-1, BP-2, ...)
inside the same transaction as CRM creation, audit and outbox. UUID remains
 the technical identifier. Existing records keep an empty number; no backfill
or numbering of SQLite/memory records. Numbers cannot be edited via CRM API.
The generic NumberRange port takes a tenant and internal range key; the adapter
requires a transaction on its own Postgres instance. Callers must supply the
same tenant as their business write. No public number allocation endpoint.
The counter row is serialized by PostgreSQL UPSERT; overflow fails the transaction.
No claim of legally gapless invoice numbering. No configurable prefix/reset,
custom fields, import/export or duplicate detection yet.

Migration 011 must be applied by the migration role and runtime grants refreshed.
Test: python3 tests/number_ranges_sql.py (portable SQL only).
D build, PostgreSQL concurrency/RLS and HTTP execution remain release gates.
