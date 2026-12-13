# Dev4.8.3 – Verwendungsnachweis (administrative foundation)

The first increment is a read-only PostgreSQL maintenance report for CRM business partners (`partner`, `crm_customers`) and PIM products (`product`, `pim_products`). It discovers direct foreign keys in the live catalog and reports each relationship separately, including history, roles, supplier links, prices, order lines and stock references as applicable. Counts are scoped by tenant and object ID, within a consistent read-only snapshot. An object referenced by two foreign keys can appear twice; do not sum counts as a unique document total.

## Podman example

From the project directory (replace example tenant and internal object ID):

```sh
podman compose --env-file neko.env -f compose.yaml -f compose.app.yaml \
  exec -T postgres psql -X -U neko -d neko -v ON_ERROR_STOP=1 \
  -v object_kind=product -v tenant=system -v object_id=example-id -f - \
  < scripts/master-usage.sql
```

For partners use `object_kind=partner`. Use the immutable internal ID, not the display number. First result `found` indicates existence; the next result lists foreign keys and counts (including zero). A missing object or zero counts never establishes eligibility for deletion.

With explicitly configured libpq connection parameters and trusted owner credentials, use `PGDATABASE=neko bash scripts/master-usage.sh product system example-id`. Never run against an unintended database. RLS is disabled for this privileged report; insufficient privileges cause an error rather than incomplete counts. Do not expose this maintenance report through a normal user-facing API.

## Scope and next steps

No schema change, no application writes, no DELETE endpoint. Direct FK references only; JSON payloads, indirect references, external integrations, retention requirements and concurrent writes require separate treatment. IAM records (tenants, organizations, users, roles) are not covered. A future application port must enforce tenant/organization permissions and provide a safe object-level summary. Any physical deletion requires a transactional server-side recheck and explicit lifecycle policy. Until then use the existing deactivation and archival actions.

Native PostgreSQL execution and browser integration remain pending. Portable checks cover script syntax, guardrails and schema reference examples; they do not prove execution against PostgreSQL.
