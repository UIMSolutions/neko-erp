# Financial master data – development preview

Migration 010 introduces PostgreSQL-only partner financial records (bank, tax, terms). Existing partner IDs and records are unchanged. Apply migrations with the schema owner and rerun scripts/postgres-runtime-grants.sql before using the restricted runtime. Back up first.

GET /api/v1/partner-finance?partner=UUID&kind=bank|tax|terms returns full authorized values. POST accepts id, partner, kind, label, value, bic, netDays, discountDays, discountBps, version. New records have empty id and version 0; updates require current version and immutable partner/kind/id. Separate crm.finance.{bank,tax,terms}.{read,manage} rights plus visible parent and scope required. HTTP 409 for stale versions, 422 invalid values. No deletion. Admin rights extend automatically; configure other roles explicitly.

Bank: normalized uppercase IBAN with MOD-97 checksum and basic structure, optional BIC format. No country-specific length verification, bank directory or ownership check. Tax: label and identifier, no official verification. Terms: payment method transfer/direct_debit/cash, 0–365 days, discount days <= net days, 0–10000 basis points; discount period and rate must both be zero or both positive. No actual payments, mandates or default-selection logic.

UI masks bank/tax values by default, but authorized API returns full data and the browser holds it. No field encryption, separate reveal privilege or approval workflow; do not enter real financial data in this unvalidated build. Business audit and mutation share a transaction; audit contains action/category, actor and correlation, not submitted identifiers or values. Authorization and mutation are not yet one transaction. TLS, restricted runtime, protected/encrypted backups and security review required before production.

Tests: portable adapter DML test, D IBAN unit test, disposable HTTP integration. Portable test does not exercise PostgreSQL RLS or D. Framework pinned to vibe-d 0.10.7; dependency resolution remains unverified.
