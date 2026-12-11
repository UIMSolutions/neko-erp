# Business Partner Management 1.1 development preview

Existing CRM IDs and organization assignments remain stable. Migration 007 extends the same table; old rows default to organization/customer/version 1. SQLite adds missing columns transactionally on startup (requires SQLite 3.35+ for UPDATE RETURNING). Back up before upgrade. PostgreSQL requires migration owner then existing runtime grants. No new grants at database level needed.

GET/POST /api/v1/customers are backward compatible with additional kind, role, version fields. POST /api/v1/customers/update accepts id, name, kind, role, version. Requires read and update authorization and an enabled CRM module. Organization is immutable in this operation. Unknown or unauthorized IDs return 403; stale authorized versions return 409. Existing protected admin roles receive the new permission in the effective catalog. Other roles must be explicitly updated. Relationship grants remain read-only; organizational deny rules apply to update. The version check and organization/tenant predicates are atomic in SQL. Policy snapshot and write are not one transaction. PostgreSQL writes a business audit entry on success; SQLite only has HTTP audit. No update integration event yet.

Roles are a single classification (customer, supplier, both, prospect), not a general role graph. Addresses, contacts, bank details, tax data, number ranges, change history, import/export and indexed pagination remain future work. UI editor lists readable records; write permission for individual records is enforced on server, not prefiltered in the UI.

Run `python3 tests/partners_sql.py` for real SQLite SQL checks. `tests/partners.py` is a disposable HTTP test. DUB pin remains 0.10.7; build and PostgreSQL runtime not verified locally. Not production ready.
