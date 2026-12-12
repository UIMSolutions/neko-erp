#!/usr/bin/env bash
# CI/disposable environment only; never restores over an existing database.
set -euo pipefail
: "${NEKO_DISPOSABLE_TEST_DB:?Set to 1 only on disposable PostgreSQL server}"
[[ "$NEKO_DISPOSABLE_TEST_DB" == 1 ]]
: "${PGDATABASE:?Set source database}"
# Reject mismatched backup tools before creating any temporary database.
server_version=$(psql -X -At -v ON_ERROR_STOP=1 -c 'SHOW server_version_num')
[[ "$server_version" =~ ^[0-9]+$ ]]
server_major=$((server_version / 10000))
for tool in pg_dump pg_restore; do
  client_version=$("$tool" --version)
  if [[ ! "$client_version" =~ PostgreSQL\)\ ([0-9]+)\. ]] || [[ "${BASH_REMATCH[1]}" != "$server_major" ]]; then
    printf 'PostgreSQL backup tool mismatch: server major %s, %s\n' "$server_major" "$client_version" >&2
    exit 1
  fi
done
source_db=$PGDATABASE
restore_db="neko_restore_${$}_${RANDOM}"
work=$(mktemp -d)
chmod 700 "$work"
created=0
cleanup(){ if [[ "$created" == 1 ]]; then dropdb --maintenance-db=postgres "$restore_db"; fi; rm -rf "$work"; }
trap cleanup EXIT
pg_dump --format=custom --file="$work/snapshot.dump" "$source_db"
createdb --maintenance-db=postgres "$restore_db"
created=1
pg_restore --exit-on-error --dbname="$restore_db" "$work/snapshot.dump"
for db in "$source_db" "$restore_db"; do
  PGDATABASE="$db" bash "$(dirname "$0")/inventory-consistency.sh"
  psql -X -At -v ON_ERROR_STOP=1 -d "$db" -c "SELECT version FROM neko_schema_migrations ORDER BY version; SELECT count(*) FROM records; SELECT count(*) FROM crm_customers; SELECT count(*) FROM crm_partner_history; SELECT count(*) FROM pim_products; SELECT count(*) FROM pim_product_history; SELECT count(*) FROM pim_variants; SELECT count(*) FROM pim_suppliers; SELECT count(*) FROM pim_prices; SELECT count(*) FROM purchase_rfqs; SELECT count(*) FROM purchase_supplier_quotes; SELECT count(*) FROM purchase_supplier_quote_lines; SELECT count(*) FROM purchase_rfq_suppliers; SELECT count(*) FROM purchase_requisitions; SELECT count(*) FROM purchase_requisition_lines; SELECT count(*) FROM purchase_orders; SELECT count(*) FROM purchase_receipts; SELECT count(*) FROM purchase_receipt_lines; SELECT count(*) FROM inventory_warehouses; SELECT count(*) FROM inventory_locations; SELECT count(*) FROM inventory_movements; SELECT count(*) FROM inventory_balance_guard; SELECT count(*) FROM inventory_receipt_targets; SELECT count(*) FROM inventory_delivery_reservations; SELECT count(*) FROM inventory_shipment_targets; SELECT count(*) FROM purchase_orders WHERE supplier_quote_id IS NOT NULL; SELECT count(*) FROM purchase_order_lines; SELECT count(*) FROM sales_orders; SELECT count(*) FROM sales_deliveries; SELECT count(*) FROM sales_delivery_lines; SELECT count(*) FROM sales_order_lines; SELECT count(*) FROM neko_tax_rates; SELECT count(*) FROM sales_quotations; SELECT count(*) FROM sales_quotation_lines; SELECT count(*) FROM pim_categories; SELECT count(*) FROM pim_product_categories; SELECT count(*) FROM crm_partner_details; SELECT count(*) FROM crm_partner_roles; SELECT count(*) FROM crm_partner_links; SELECT count(*) FROM crm_partner_finance; SELECT count(*) FROM neko_number_ranges; SELECT count(*) FROM neko_field_definitions; SELECT count(*) FROM crm_custom_values; SELECT count(*) FROM audit_events; SELECT count(*) FROM neko_notifications; SELECT count(*) FROM pg_policies WHERE schemaname='public' AND policyname IN ('tenant_scope','record_scope');" > "$work/$( [[ "$db" == "$source_db" ]] && echo source || echo restored ).counts"
done
diff -u "$work/source.counts" "$work/restored.counts"
echo 'PostgreSQL restore drill: schema versions, counts and policy count match'
