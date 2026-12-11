# Custom fields (Dev6)
PostgreSQL only. Migration 012 adds tenant-scoped immutable definitions and partner values. Run migrations with the migration role, then reapply runtime grants. Existing data remains unchanged.

A tenant administrator creates a field via POST /api/v1/custom-fields/define with key (lowercase ASCII letters, digits, underscore, max 64), kind (text, integer, boolean), de and en labels (max 120 bytes each). Definitions cannot be changed or deleted. The CRM module must be enabled.

GET /api/v1/custom-fields?partner=UUID returns definitions and existing values. POST /api/v1/custom-fields accepts partner, key, value (string), version (0 for creation). The server derives kind from the stored definition. Integers must be canonical signed 64-bit decimal strings; booleans are true/false strings, text up to 1000 bytes. Unset is distinct from an explicitly saved empty text or false. Values use compare-and-swap; conflicts return 409. The UI is a separate CRM page with dynamic controls. All fields share crm.customfields.read/manage and existing customer visibility and organizational checks. Do not store sensitive data requiring individual field permissions. No per-field permissions, required fields, defaults, deletion, decimal/date/list types, custom field search or transactional authorization yet. HTTP audit is present, not atomic business audit.

Run python3 tests/custom_fields_sql.py for portable SQL validation; D and PostgreSQL runtime tests are still required. Exact vibe-d dependency remains 0.10.7; resolution has not been verified.
