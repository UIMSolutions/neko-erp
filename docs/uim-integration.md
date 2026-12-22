# UIM integration: staged ERP contract validation

## Baseline (2026-12-21)

- Production ERP manifest depends on vibe.d 0.10.7 only; no UIM dependency has been added to the application or its lockfile.
- Foundation stable 0.2.0 and Framework release candidate 26.12.3-rc.1 were registry-validated, including the local ERP contract (LDC 1.43.0 / DUB 1.42.0). On 2026-12-22, DUB metadata listed stable 26.12.3 and all 11 subpackages at exact canonical tag `v26.12.3` commit `59b365b12605bd8ceabf7a5263a6b0ac0d18f6bd`, identical to the validated RC. The fixture now targets the exact stable version. Stable native validation is separately in progress; the RC result is not proof of stable execution.
- The previous private main runs Kernel validation 50784835571 and Private UIM candidate validation 50784835782 failed before any recorded steps; logs were unavailable. This is not evidence of a source failure or successful validation. Preserve all existing kernel, database, HTTP, container and security regression checks.
- Old PRs #6 and #7 target historical candidates. Reconcile them after this new gate is validated; do not merge stale candidate pins blindly.

## Mapping

| ERP boundary | UIM contract | Decision |
|---|---|---|
| Product and partner string IDs; material/business numbers | Foundation StringId | Test exact text and leading zeros, no database change |
| Optional numeric table keys | Foundation LongId | Test assigned zero vs unassigned, do not reinterpret revision counters |
| Explicitly UUID-shaped integration event IDs | Foundation UuidId | Optional validation for UUID contracts only; no blanket replacement |
| Tenant-local product identity | Foundation TypedIdentifier composite key | Test tenant separation; leave SQL keys and authorization unchanged |
| Identifier JSON conversion | Framework core adapter | Test text, numeric and UUID round-trip; no implicit persistence migration |

## Procedure

The private contract test imports three actual domain modules and uses a standalone DUB manifest with exact release versions. It checks registry commit identity, a fresh dependency cache, resolved graph, and LDC execution. The actual ERP baseline and native kernel remain separate gates. The public Framework candidate job still checks out public code only and does not receive private source.

Next: validate both private workflows and the stable contract, then propose a narrowly scoped application adapter only if evidence shows clear benefit. Retain the current database/wire schemas, permission checks, tenant boundaries and existing tests. No production compatibility or security certification is implied.
