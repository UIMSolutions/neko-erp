# Dev2.4 — Integration & Quality Assurance

Development candidate, not a production release. The exact vibe-d 0.10.7 pin is unchanged. Schema 040 introduces immutable-master triggers; no stock data transformation is required. After applying migrations as the owner, reapply scripts/postgres-runtime-grants.sql before using the restricted runtime. The version-column UPDATE grant is necessary for PostgreSQL row locks; actual UPDATE/DELETE of warehouse/location rows is rejected by triggers. A future master lifecycle must deliberately replace these triggers. Never grant the runtime table-owner or superuser privileges.

The stock replay path additionally checks authorization on the existing movement. This release adds disposable HTTP coverage for SQLite unavailability, PostgreSQL inventory creation, replay, key conflicts, cross-tenant access, competing debits, cursor pagination and read-only users. Independent psql sessions exercise database-side concurrent debits, not merely HTTP requests which may be serialized by the server. Restricted-role SQL tests check locks, immutability, guard privacy and RLS. These tests run in the existing CI after role grants; the HTTP suite runs against both owner and runtime. All test databases must be disposable.

Local validation: Python portable SQL regressions, Node renderer/workspace tests, manifest and shell syntax. Native D/DUB/PostgreSQL and browser validation remain release gates; adding tests is not the same as passing them. See CI workflow for setup. No alternative vibe.d version was selected. Other modules' locking privileges were not audited in this inventory-focused step.

Future purchase receipt integration must use migration 041 or later. No inventory integration consumer is introduced here.
