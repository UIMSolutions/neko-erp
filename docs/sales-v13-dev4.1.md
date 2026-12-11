# Tax registry and document calculation foundation

Migration 024 adds append-only effective-dated tax rates. Code and start form the tenant-local key. Latest start <= requested UTC time wins in the domain resolver; no implicit zero rate. Backdated entries are allowed; no legal jurisdiction or tax classification is inferred. Runtime role has SELECT/INSERT only. GET/POST /api/v1/tax-rates require root-resource sales.tax.read; POST additionally requires sales.tax.manage. HTTP audit is not atomic with the write.

Document arithmetic sums independently rounded lines (1–20), guarding signed 64-bit totals. It is not yet exposed via HTTP or integrated with orders or quotations. No persistent document tax snapshots, product classification or discount authorization yet. Existing documents unchanged. PostgreSQL and D execution still require CI.
