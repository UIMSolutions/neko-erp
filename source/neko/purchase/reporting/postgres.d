module neko.purchase.reporting.postgres;
import neko.purchase.reporting.model;
import neko.purchase.reporting.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
final class PostgresPurchaseReports : PurchaseReportStore {
 private Postgres db;
 this(Postgres d){db=d;}
 PurchaseReportRow[] rows(AccessFilter report,AccessFilter orders,AccessFilter demand,AccessFilter rfq,AccessFilter quotes,AccessFilter receipts){
  if(!report.granted||!report.tenant.length||!report.actor.length)throw new PurchaseReportForbidden;
  foreach(a;[orders,demand,rfq,quotes,receipts])if(!a.granted||a.tenant!=report.tenant||a.actor!=report.actor)throw new PurchaseReportForbidden;
  PurchaseReportRow[] result;
  foreach(r;db.scopedQuery(report.tenant,"SELECT 'order',o.id,o.organization,o.status,o.currency,o.total_minor,0,0,0,'' AS demand_id,'' AS rfq_id,'' AS order_id FROM purchase_orders o WHERE o.tenant=$1 UNION ALL SELECT 'requisition',d.id,d.organization,d.status,'',0,0,0,0,'','','' FROM purchase_requisitions d WHERE d.tenant=$1 UNION ALL SELECT 'rfq',r.id,r.organization,'recorded','',0,0,0,0,r.requisition_id,'','' FROM purchase_rfqs r WHERE r.tenant=$1 UNION ALL SELECT 'supplierquote',q.id,r.organization,'recorded',q.currency,q.total_minor,0,0,0,q.requisition_id,q.rfq_id,'' FROM purchase_supplier_quotes q JOIN purchase_rfqs r ON r.tenant=q.tenant AND r.id=q.rfq_id AND r.requisition_id=q.requisition_id WHERE q.tenant=$1 UNION ALL SELECT 'receipt',g.id,o.organization,g.status,'',0,0,0,0,'','',g.order_id FROM purchase_receipts g JOIN purchase_orders o ON o.tenant=g.tenant AND o.id=g.order_id WHERE g.tenant=$1 UNION ALL SELECT 'fulfillment',o.id,o.organization,o.status,'',0,CASE WHEN EXISTS (SELECT 1 FROM purchase_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id) AND NOT EXISTS (SELECT 1 FROM purchase_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id AND l.quantity>COALESCE((SELECT SUM(d.quantity) FROM purchase_receipt_lines d JOIN purchase_receipts h ON h.tenant=d.tenant AND h.id=d.receipt_id AND h.order_id=d.order_id WHERE d.tenant=l.tenant AND d.order_id=l.order_id AND d.line_no=l.line_no AND h.status<>'cancelled'),0)) THEN 1 ELSE 0 END,CASE WHEN EXISTS (SELECT 1 FROM purchase_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id) AND NOT EXISTS (SELECT 1 FROM purchase_order_lines l WHERE l.tenant=o.tenant AND l.order_id=o.id AND l.quantity>COALESCE((SELECT SUM(d.quantity) FROM purchase_receipt_lines d JOIN purchase_receipts h ON h.tenant=d.tenant AND h.id=d.receipt_id AND h.order_id=d.order_id WHERE d.tenant=l.tenant AND d.order_id=l.order_id AND d.line_no=l.line_no AND h.status='posted'),0)) THEN 1 ELSE 0 END,CASE WHEN EXISTS (SELECT 1 FROM purchase_receipt_lines d JOIN purchase_receipts h ON h.tenant=d.tenant AND h.id=d.receipt_id AND h.order_id=d.order_id WHERE d.tenant=o.tenant AND d.order_id=o.id AND h.status='posted') THEN 1 ELSE 0 END,'','',o.id FROM purchase_orders o WHERE o.tenant=$1 AND o.status='released'",[report.tenant])){
   auto resource=Resource(report.tenant,r[2],r[1]);
   // Receipts use the same parent order resource as their operational API.
   auto parent=Resource(report.tenant,r[2],r[11]);
   if(r[0]=="receipt"||r[0]=="fulfillment"){
    if(!report.allows(parent)||!orders.allows(parent)||!receipts.allows(parent))continue;
   }else{
    if(!report.allows(resource))continue;
    switch(r[0]){
     case "order":if(!orders.allows(resource))continue;break;
     case "requisition":if(!demand.allows(resource))continue;break;
     case "rfq":if(!rfq.allows(resource)||!demand.allows(Resource(report.tenant,r[2],r[9])))continue;break;
     case "supplierquote":if(!quotes.allows(resource)||!rfq.allows(Resource(report.tenant,r[2],r[10]))||!demand.allows(Resource(report.tenant,r[2],r[9])))continue;break;
     default:continue;
    }
   }
   result~=PurchaseReportRow(r[0],r[1],r[2],r[3],r[4],r[5],r[6]=="1",r[7]=="1",r[8]=="1");
  }
  return result;
 }
}
