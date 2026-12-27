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

## First production increment (2026-12-22)

PR #15 validated the stable registry releases (Foundation 0.2.0, Framework 26.12.3) and passed both the private candidate workflow and the full kernel workflow before merging. The following increment introduces only Foundation core as an exact production dependency, also pinned in the lockfile. Framework remains a separate contract-test dependency.

CRM Customer now stores a domain-tagged `StringId!"Customer"` internally, retaining the existing public string accessor, constructor, persistence and wire formats, permission checks and tenant boundaries. The application service compares typed IDs after the existing write check. Leading zeros, legacy opaque textual IDs, default/unassigned behavior, empty ID rejection and tenant isolation are covered by D unit tests. The private struct layout changes; downstream native binaries must be rebuilt. No database migration or UUID conversion is introduced.

Targeted local LDC 1.43.0 / DUB 1.42.0 unit tests exercised the actual domain, service and in-memory adapter with Foundation 0.2.0. Full production build, private candidate checks, kernel and container CI remain mandatory before merging this increment. The resolved graph gate checks the exact production Foundation core and strings versions, and excludes Framework. No production compatibility or security certification is implied.

## Second production increment: PIM identifiers

Product retains its mutable string DTO fields and existing aggregate construction, SQL and HTTP contracts. The domain exposes separate Foundation ProductId and MaterialNumber types through computed accessors; an empty input remains unassigned. The application service distinguishes new products using assignment state and matches updates by typed product identity, retaining the existing tenant/read/write filters and optimistic revision check. The repository-assigned material number remains unchanged on updates. No extra production dependency, database migration, UUID conversion or parallel identifier storage is introduced.

Domain and service regression tests cover leading zeros, opaque material numbers, empty fields, distinct domain types, create/update, tenant isolation, denied IDs, stale revisions and preservation of the assigned number. The private contract fixture now uses the actual CRM and PIM typed domain accessors for the existing JSON adapter checks. Targeted DUB/LDC tests passed locally; full kernel, private contract and container validation are required for the exact candidate before merge.

## Third production increment: Sales and Purchase document identities

SalesOrder also represents quotations, so the shared DTO exposes SalesDocumentId and SalesDocumentNumber, rather than assuming that every record is an order. PurchaseOrder uses distinct PurchaseOrderId and PurchaseOrderNumber. Product references and material-number snapshots reuse the PIM types; both customer and supplier references reuse the CRM CustomerId because they address the same CRM partner records. Computed typed accessors retain one source of truth and the existing DTO, SQL and HTTP contracts. No change to amount, quantity, revision, or authorization rules is intended.

Sales order transition uses typed document identity, and Sales and Purchase creation use typed product/partner matching and typed duplicate detection. Purchase total validation also distinguishes opaque product IDs, including leading zeros. Existing authorization checks and raw storage ports remain in place. Local targeted DUB/LDC tests (11 modules) passed against Foundation 0.2.0; full ERP Kernel and private candidate CI remain required before merging. The increment was prepared against the PIM candidate, then reapplied to the PIM merge commit after all pre-merge gates passed. Post-merge main validation remains required.

## Fourth production increment: Inventory and document line identities

Warehouse, location and stock movement identifiers remain opaque text; computed accessors preserve DTO and SQL/HTTP contracts. Delivery and receipt positions use separately tagged LongId values; domain positions are valid only in the existing range 1–20 (zero is an absence sentinel here, not a limitation of Foundation numeric identifiers). Existing quantity, revision and status semantics are unaffected. Reservation and receipt movement keys mirror the database identity (tenant, delivery/receipt ID, line number) with distinct tagged composite values. The reservation adapter matches persisted delivery lines using the key built from the already authorized tenant and requested delivery, preserving all existing authorization checks, SQL constraints, locking and transaction behavior. No extra production dependency, database migration or UUID conversion is introduced.

Targeted local DUB/LDC tests (14 modules) passed with Foundation 0.2.0, covering leading zeros, invalid/unassigned positions, tenant/document/position distinction, and matching reservation and ledger keys. The PostgreSQL adapter change requires full native build and integration CI; it was not compiled by the targeted fixture. The candidate is based on the actual Sales/Purchase merge commit after all pre-merge gates passed. Post-merge main and candidate CI must be green before merging.

## Fifth production increment: integration event identity

Inventory PR #19 and its actual main merge were subsequently validated successfully. The outbox identifier remains opaque text, including historical non-UUID IDs and the exact casing of existing UUID-shaped text. EventId exposes that identity without normalization. EventUuid is an explicit strict view for callers with a UUID contract; the fromUuid factory uses the Foundation UUID type and rejects nil values. Inventory warehouse/movement, receipt and shipment event producers use the factory with the existing Phobos randomUUID generator. The dispatcher, retry, receipt deduplication, SQL schema and public wire format are unchanged. Other producers are not migrated indiscriminately.

Local targeted DUB/LDC tests (16 modules) passed with Foundation 0.2.0, including opaque and upper-case legacy IDs, nil rejection, UUID round trips and unchanged bus dispatch. The private JSON contract now exercises the actual event UUID accessor. Native ERP CI remains mandatory for the changed Inventory producer adapters, private contract and full database/container checks.

## Sixth production increment: typed inventory position matching

The existing numeric position rule (1–20) is shared within each document domain by its line DTO, remaining-quantity DTO, and Inventory references. Sales and Purchase adapters match available positions using the corresponding tagged identifier. Receipt and shipment consumers verify assigned, unique tenant/document/position keys before posting or replay, retaining all existing exact ledger comparisons, SQL queries, authorization, location locks and transaction boundaries. The private contract exercises the actual typed line and composite keys; JSON conversion remains restricted to scalar IDs, with no automatic composite serialization. No schema or wire change is intended. Full native kernel and private contract CI remain mandatory before merging.
