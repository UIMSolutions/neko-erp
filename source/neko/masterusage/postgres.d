module neko.masterusage.postgres;
import neko.masterusage.ports;
import neko.persistence.adapters.postgres;
// Only reviewed tenant-keyed references with existing runtime SELECT grants.
// This is an informational subset, not a deletion eligibility check.
final class PostgresMasterUsage : MasterUsageStore {
 private Postgres db;
 this(Postgres d){db=d;}
 UsageEntry[] references(string tenant,string kind,string id){
  string[][] refs;
  if(kind=="partner")refs=[["crm_partner_details","partner"],["crm_partner_roles","partner"],["crm_partner_links","partner"],["crm_partner_links","target"],["crm_partner_finance","partner"],["crm_custom_values","partner"],["crm_partner_history","partner"],["pim_suppliers","partner"],["sales_orders","customer"],["sales_quotations","customer"],["purchase_orders","supplier"],["purchase_rfq_suppliers","supplier"]];
  else if(kind=="product")refs=[["pim_product_categories","product"],["pim_variants","product"],["pim_suppliers","product"],["pim_prices","product"],["pim_product_history","product"],["sales_order_lines","product"],["sales_quotation_lines","product"],["purchase_order_lines","product"],["purchase_requisition_lines","product"],["inventory_movements","product"]];
  else throw new Exception("invalid_kind");
  string sql;
  foreach(r;refs){if(sql.length)sql~=" UNION ALL ";sql~="SELECT '"~r[0]~"' AS relation, '"~r[1]~"' AS field, count(*)::text FROM public."~r[0]~" WHERE tenant=$1 AND "~r[1]~"=$2";}
  UsageEntry[] result;
  foreach(row;db.scopedQuery(tenant,sql~" ORDER BY 1,2",[tenant,id]))result~=UsageEntry(row[0],row[1],row[2]);
  return result;
 }
}
