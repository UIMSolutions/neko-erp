# Purchase requisitions (Dev3)

PostgreSQL schema 031. Apply runtime grants after migration. New module contribution `requisitions`.

GET/POST `/api/v1/purchase-requisitions`; GET `/api/v1/requisition-organizations`; POST `/api/v1/purchase-requisitions/transition`.
Create: `{ "organization": "org", "purpose": "Demand", "lines": [{"product":"uuid","quantity":100,"requiredAt":1800000000}] }`. Required date is UTC Unix seconds, not before creation. Requester comes from authenticated actor. Products must be visible and active. Maximum 20 unique products, integer quantity 1–1000000. Purpose max 500 UTF-8 bytes.
Transition: `{ "id":"uuid", "status":"submitted", "version":1,"reason":"" }`. Draft -> submitted/cancelled; submitted -> approved/rejected. Rejected/cancelled require reason; other targets require empty reason. Self-approval forbidden in adapter. Each action needs scoped read and action permissions. No owner-only submission rule. No conversion yet; approved is terminal. Header and lines cannot be edited through API. List limited to 100 per organization. Authorization is request-local; product list visibility limits apply. No stock or financial posting.
Audit and outbox in same transaction. Events purchase.requisition.{created,submitted,approved,rejected,cancelled}.v1. Runtime role has SELECT/INSERT and header status/version/reason UPDATE only.
Portable regression uses SQLite for schema, keys and CAS; PostgreSQL trigger/locks/RLS, D compilation and browser integration need CI validation. No production release.
