# UIM Business consolidation: Neko ERP domain migration

Source: [uim-business, master at 2d761bfc](https://github.com/UIMSolutions/uim-business/tree/2d761bfc21caedabecf93066f8633f996f63887b).

The old DUB package depended on sibling source trees and vibe-d 0.9.5. Its generic CRUD containers accept UUIDs and expose unscoped collection operations; several methods are placeholders. We do not import the package or reproduce its REST API.

## Ownership

| Source module group | Current target / disposition |
| --- | --- |
| companies, organization, customers, common/address, common/contact | Existing CRM Customer/PartnerDetail/PartnerRelation and IAM Organization. No duplicate partner or address entity. |
| common/currency | ERP money policy and minor-unit calculations; reusable currency/country/email value objects belong to UIM Domains. |
| leads/lead.d | CRM pipeline Lead, stable text identifier, partner reference, subject, company name, qualification notes, estimate, close time and contact restriction metadata. Duplicate address/person fields remain in partner master context. |
| opportunities/opportunity.d | CRM pipeline Opportunity, existing CustomerId, optional originating LeadId, estimate and close probability, need/solution. No separate contact or company master. |
| competitors | Empty legacy shell; future CRM competitor relations should use the existing partner master where appropriate. |
| orders, sales/order, quotes | Existing sales order/quotation models, ports, services and lifecycle. Commented project-specific quote lines remain design input, not migrated executable logic. |
| products, orders/product, quotes/product, services | Existing PIM Product, pricing and units; service catalogue variants need explicit requirements. |
| invoices, sales/invoice | A calculation-only InvoiceDraft with distinct invoice IDs/numbers, partner and optional source sales document reference, payment term code, billing snapshot and due date. Reuses money calculation, not copied string totals. No posting, issuance, payment, corrections, tax or fiscal numbering guarantee. |
| projects, tasks | Legacy entity shells and field notes, no implemented project/task business rules. Future project/PSA bounded context is separate from sales, CRM and inventory. |
| documents, folders, ecm | UIM Domains Documents; ERP files module for authorized business attachments. |
| models, base, object_, mixins, store | Foundation typed identifiers, domain contracts and existing ERP architecture; no global DBUSStore or copied CRUD. |
| security, organization | Existing IAM, authorization and audited application boundaries. No migration of legacy sensitive user fields or auth logic. |
| grundschutz, support, crm/package | Placeholders, not functional runtime modules. |

## Adapted fields and validation

- All new identifiers use the existing Foundation StringId. Leading zeroes are preserved, absent references are unassigned, and IDs are distinguishable from partner and sales IDs.
- The legacy monetary values were strings (including currency and base-currency duplicate amounts). Forecast and draft values use nonnegative minor units, with unknown estimates distinct from zero estimates. Forecast probability uses basis points; -1 is unknown. The existing supported-currency allow-list is extracted without expanding it.
- Lifecycle enums and transition predicates are proposed minimal domain rules. Vendor-specific status codes require an explicit mapping before any external import.
- Contact restriction metadata has an unknown state and never grants communication consent. Do not copy addresses, email contents, personal identity fields or vendor-specific owner identifiers into pipeline entities.
- No persistence, HTTP endpoints, grants, permissions or data migration are activated. Future integration must bind authenticated tenant/organization, validate all referenced partners and documents, implement optimistic revision checks, audit events and migration/RLS tests.
- A draft calculation is not an invoice legal or accounting workflow. Before enabling billing, specify tax semantics, invoice line and immutable document snapshots, numbering, currency precision, rounding, credit notes and permission boundaries.

No executable behaviour is removed from existing ERP paths. Existing prices/orders/quotations/supplier quotes still accept exactly EUR, USD, GBP and CHF; the shared check is located in the money domain. The full historical source remains available until the migration CI and retirement audit finish.
