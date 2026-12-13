# Dev4.8.3.2 — IAM where-used reports

The existing read-only POST /api/v1/master-usage now accepts tenant, organization, user and role as well as partner and product. Each IAM list has a Where used / Verwendung action for administrators. The secondary sidebar shows aggregate counts only, including selected JSON record assignments (exact role array membership, parent, organization, grant and relationship user) and reviewed relational references. Counts may overlap. No IDs of referencing records, credentials or payloads are returned.

Organization, user and role reports use the session tenant and require the corresponding read permission and administrator role. Tenant reports are the explicit exception: only an administrator in system with tenants.read may select an existing tenant, and the query is scoped to that tenant. Tenant reports count IAM record kinds and selected core tables, not all data. Audit counts may change as requests are recorded.

No new migration, grants or delete endpoint. Both complete and deletionAllowed remain false. Indirect references, retention, transactional deletion, native build and browser validation remain open. The administrative FK catalog report remains separate. Native disposable integration: tests/master_usage_http.py.
