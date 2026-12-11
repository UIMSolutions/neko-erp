module neko.sales.reporting.postgres;
import neko.sales.reporting.model;
import neko.sales.reporting.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
final class PostgresReports : ReportStore {
 private Postgres db;
 this(Postgres d){db=d;}
 ReportRow[] rows(AccessFilter report,AccessFilter orders,AccessFilter quotes,AccessFilter deliveries){
  if(!report.granted||!report.tenant.length||orders.tenant!=report.tenant||quotes.tenant!=report.tenant||deliveries.tenant!=report.tenant)throw new ReportForbidden;
  ReportRow[] result;
  foreach(r;db.scopedQuery(report.tenant,"SELECT 'order',o.id,o.organization,o.status,o.currency,o.total_minor,0,0 FROM sales_orders o WHERE o.tenant=$1 UNION ALL SELECT 'quotation',q.id,q.organization,q.status,q.currency,q.total_minor,0,0 FROM sales_quotations q WHERE q.tenant=$1 UNION ALL SELECT 'fulfillment',o.id,o.organization,o.status,o.currency,0,CASE WHEN EXISTS (SELECT 1 FROM sales_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id) AND NOT EXISTS (SELECT 1 FROM sales_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id AND l.quantity>COALESCE((SELECT SUM(d.quantity) FROM sales_delivery_lines d JOIN sales_deliveries h ON h.tenant=d.tenant AND h.id=d.delivery_id AND h.order_id=d.order_id WHERE d.tenant=l.tenant AND d.order_id=l.order_id AND d.line_no=l.line_no AND h.status<>'cancelled'),0)) THEN 1 ELSE 0 END,CASE WHEN EXISTS (SELECT 1 FROM sales_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id) AND NOT EXISTS (SELECT 1 FROM sales_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id AND l.quantity>COALESCE((SELECT SUM(d.quantity) FROM sales_delivery_lines d JOIN sales_deliveries h ON h.tenant=d.tenant AND h.id=d.delivery_id AND h.order_id=d.order_id WHERE d.tenant=l.tenant AND d.order_id=l.order_id AND d.line_no=l.line_no AND h.status='shipped'),0)) THEN 1 ELSE 0 END FROM sales_orders o WHERE o.tenant=$1 AND o.status='released'",[report.tenant])){
   auto resource=Resource(report.tenant,r[2],r[1]);
   if(!report.allows(resource))continue;
   if(r[0]=="quotation"){if(!quotes.allows(resource))continue;}
   else if(!orders.allows(resource)||(r[0]=="fulfillment"&&!deliveries.allows(resource)))continue;
   result~=ReportRow(r[0],r[1],r[2],r[3],r[4],r[5],r[6]=="1",r[7]=="1");
  }
  return result;
 }
}
