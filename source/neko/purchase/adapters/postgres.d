module neko.purchase.adapters.postgres;
import neko.purchase.domain.model;
import neko.purchase.application.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresPurchase : PurchaseStore {
 private Postgres db; private PostgresNumberRange numbers; private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}

 PurchaseOrder[] list(AccessFilter f){PurchaseOrder[] result;if(!f.granted||!f.tenant.length)return result;
  foreach(org;f.organizations)foreach(r;db.scopedQuery(f.tenant,"SELECT id,number,organization,supplier,supplier_name,currency,created,status,version,cancellation_reason,coalesce(requisition_id,''),coalesce(supplier_quote_id,''),award_reason FROM purchase_orders WHERE tenant=$1 AND organization=$2 ORDER BY created DESC,id LIMIT 100",[f.tenant,org])){
   if(!f.allows(Resource(f.tenant,r[2],r[0])))continue;
   PurchaseOrder o;o.id=r[0];o.number=r[1];o.organization=r[2];o.supplier=r[3];o.supplierName=r[4];o.currency=r[5];o.created=to!long(r[6]);o.status=r[7];o.revision=to!long(r[8]);o.cancellationReason=r[9];o.requisitionId=r[10];o.supplierQuoteId=r[11];o.awardReason=r[12];
   foreach(l;db.scopedQuery(f.tenant,"SELECT product,product_number,product_name,unit,coalesce(price_id,''),relation_id,supplier_sku,quantity,amount_minor,lead_days,minimum FROM purchase_order_lines WHERE tenant=$1 AND order_id=$2 ORDER BY line_no",[f.tenant,o.id]))o.lines~=PurchaseLine(l[0],l[1],l[2],l[3],l[4],l[5],l[6],to!long(l[7]),to!long(l[8]),to!long(l[9]),to!long(l[10]),0,0,0);
   result~=o;
  }return result;
 }
 void transition(AccessFilter read,AccessFilter write,string id,string target,string reason,long revision,string correlation){
  validatePurchaseTransition(target,reason,revision);
  auto tenant=read.tenant;if(!tenant.length||write.tenant!=tenant||!write.actor.length||!correlation.length)throw new PurchaseForbidden;
  db.transaction({
   auto rows=db.scopedQuery(tenant,"SELECT organization,number,supplier,status,version FROM purchase_orders WHERE tenant=$1 AND id=$2 FOR UPDATE",[tenant,id]);
   if(rows.length!=1)throw new PurchaseForbidden;
   auto r=rows[0];auto resource=Resource(tenant,r[0],id);
   if(!read.allows(resource)||!write.allows(resource))throw new PurchaseForbidden;
   if(r[3]!="draft"||to!long(r[4])!=revision)throw new PurchaseConflict;
   if(target=="released"){
    if(db.scopedQuery(tenant,"SELECT id FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$3 AND status='active' AND partner_role IN ('supplier','both') FOR SHARE",[tenant,r[2],r[0]]).length!=1)throw new PurchaseConflict;
    auto lines=db.scopedQuery(tenant,"SELECT product,relation_id,quantity FROM purchase_order_lines WHERE tenant=$1 AND order_id=$2 ORDER BY product",[tenant,id]);
    if(!lines.length)throw new PurchaseConflict;
    foreach(l;lines){
     if(db.scopedQuery(tenant,"SELECT id FROM pim_products WHERE tenant=$1 AND id=$2 AND status='active' FOR SHARE",[tenant,l[0]]).length!=1)throw new PurchaseConflict;
     if(db.scopedQuery(tenant,"SELECT id FROM pim_suppliers WHERE tenant=$1 AND product=$2 AND id=$3 AND partner=$4 AND minimum<=$5 FOR SHARE",[tenant,l[0],l[1],r[2],l[2]]).length!=1)throw new PurchaseConflict;
    }
   }
   if(db.scopedQuery(tenant,"UPDATE purchase_orders SET status=$3,cancellation_reason=$4,version=version+1 WHERE tenant=$1 AND id=$2 AND version=$5 AND status='draft' AND organization=$6 RETURNING id",[tenant,id,target,reason,to!string(revision),r[0]]).length!=1)throw new PurchaseConflict;
   auto action="purchase.order."~target;
   db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,write.actor,action,"business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);
   events.append(IntegrationEvent(randomUUID().toString(),tenant,action~".v1",JSONValue(["id":id,"number":r[1]]).toString()));
  });
 }
 private string[] source(AccessFilter read,AccessFilter convert,string id,long revision,bool lock){
  if(!read.tenant.length||read.tenant!=convert.tenant||read.actor!=convert.actor||!read.actor.length)throw new PurchaseForbidden;
  auto rows=db.scopedQuery(read.tenant,"SELECT organization,number,status,version FROM purchase_requisitions WHERE tenant=$1 AND id=$2"~(lock?" FOR UPDATE":""),[read.tenant,id]);
  if(rows.length!=1)throw new PurchaseForbidden;
  auto r=rows[0];auto resource=Resource(read.tenant,r[0],id);
  if(!read.allows(resource)||!convert.allows(resource))throw new PurchaseForbidden;
  if(r[2]!="approved"||to!long(r[3])!=revision)throw new PurchaseConflict;
  return r;
 }
 PurchaseRequestLine[] demand(AccessFilter read,AccessFilter convert,string id,long revision){
  source(read,convert,id,revision,false);PurchaseRequestLine[] result;
  foreach(l;db.scopedQuery(read.tenant,"SELECT product,quantity FROM purchase_requisition_lines WHERE tenant=$1 AND requisition_id=$2 ORDER BY line_no",[read.tenant,id]))result~=PurchaseRequestLine(l[0],to!long(l[1]));
  return result;
 }
 PurchaseOrder create(string tenant,PurchaseOrder o,string actor,string correlation,AccessFilter read=AccessFilter.init,AccessFilter convert=AccessFilter.init,long revision=0){
  auto total=o.total();if(!tenant.length||!actor.length||!correlation.length)throw new PurchaseForbidden;
  db.transaction({
   string[] req;
   if(o.requisitionId.length){
    if(read.tenant!=tenant||convert.tenant!=tenant||read.actor!=actor||convert.actor!=actor)throw new PurchaseForbidden;
    req=source(read,convert,o.requisitionId,revision,true);
    if(req[0]!=o.organization)throw new PurchaseConflict;
    auto demandRows=db.scopedQuery(tenant,"SELECT product,quantity,unit FROM purchase_requisition_lines WHERE tenant=$1 AND requisition_id=$2 ORDER BY line_no",[tenant,o.requisitionId]);
    if(demandRows.length!=o.lines.length)throw new PurchaseConflict;
    foreach(i,l;o.lines)if(demandRows[i][0]!=l.product||to!long(demandRows[i][1])!=l.quantity||demandRows[i][2]!=l.unit)throw new PurchaseConflict;
   }
   if(db.scopedQuery(tenant,"SELECT id FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$3 AND version=$4 AND status='active' AND partner_role IN ('supplier','both') FOR SHARE",[tenant,o.supplier,o.organization,to!string(o.supplierVersion)]).length!=1)throw new PurchaseConflict;
   foreach(l;o.lines){
    if(db.scopedQuery(tenant,"SELECT id FROM pim_products WHERE tenant=$1 AND id=$2 AND version=$3 AND status='active' FOR SHARE",[tenant,l.product,to!string(l.productVersion)]).length!=1)throw new PurchaseConflict;
    if(db.scopedQuery(tenant,"SELECT id FROM pim_suppliers WHERE tenant=$1 AND product=$2 AND id=$3 AND partner=$4 AND version=$5 AND sku=$6 AND lead_days=$7 AND minimum=$8 AND minimum<=$9 FOR SHARE",[tenant,l.product,l.relationId,o.supplier,to!string(l.relationVersion),l.supplierSku,to!string(l.leadDays),to!string(l.minimum),to!string(l.quantity)]).length!=1)throw new PurchaseConflict;
    if(db.scopedQuery(tenant,"SELECT id FROM pim_prices WHERE tenant=$1 AND product=$2 AND id=$3 AND version=$4 AND kind='purchase' AND currency=$5 AND amount_minor=$6 AND minimum<=$7 AND starts<=$8 AND (ends=0 OR ends>$8) FOR SHARE",[tenant,l.product,l.priceId,to!string(l.priceVersion),o.currency,to!string(l.amountMinor),to!string(l.quantity),to!string(o.created)]).length!=1)throw new PurchaseConflict;
   }
   o.number="PO-"~to!string(numbers.next(tenant,"purchase_order"));
   if(!o.requisitionId.length)
   db.scopedQuery(tenant,"INSERT INTO purchase_orders(tenant,id,number,organization,supplier,supplier_name,currency,created,total_minor) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9)",[tenant,o.id,o.number,o.organization,o.supplier,o.supplierName,o.currency,to!string(o.created),to!string(total)]);
   else
   db.scopedQuery(tenant,"INSERT INTO purchase_orders(tenant,id,number,organization,supplier,supplier_name,currency,created,total_minor,requisition_id) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)",[tenant,o.id,o.number,o.organization,o.supplier,o.supplierName,o.currency,to!string(o.created),to!string(total),o.requisitionId]);
   foreach(i,l;o.lines)db.scopedQuery(tenant,"INSERT INTO purchase_order_lines(tenant,order_id,line_no,supplier,product,product_number,product_name,unit,price_id,relation_id,supplier_sku,quantity,amount_minor,lead_days,minimum) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)",[tenant,o.id,to!string(i+1),o.supplier,l.product,l.number,l.name,l.unit,l.priceId,l.relationId,l.supplierSku,to!string(l.quantity),to!string(l.amountMinor),to!string(l.leadDays),to!string(l.minimum)]);
   db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"purchase.order.created","business","committed",correlation,to!string(o.created)]);
   events.append(IntegrationEvent(randomUUID().toString(),tenant,"purchase.order.created.v1",JSONValue(["id":o.id,"number":o.number]).toString()));
   if(o.requisitionId.length){
    if(db.scopedQuery(tenant,"UPDATE purchase_requisitions SET status='converted',version=version+1 WHERE tenant=$1 AND id=$2 AND status='approved' AND version=$3 RETURNING id",[tenant,o.requisitionId,to!string(revision)]).length!=1)throw new PurchaseConflict;
    db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"purchase.requisition.converted","business","committed",correlation,to!string(o.created)]);
    events.append(IntegrationEvent(randomUUID().toString(),tenant,"purchase.requisition.converted.v1",JSONValue(["id":o.requisitionId,"number":req[1],"orderId":o.id,"orderNumber":o.number]).toString()));
   }
  });return o;
 }
 PurchaseOrder award(AccessFilter[] f,string id,long revision,string reason,string orderId,string correlation){
  if(f.length!=9||!correlation.length)throw new PurchaseForbidden;
  auto t=f[0].tenant,actor=f[0].actor;
  foreach(a;f)if(!a.granted||a.tenant!=t||a.actor!=actor||!t.length||!actor.length)throw new PurchaseForbidden;
  PurchaseOrder o;
  db.transaction({
   auto q=db.scopedQuery(t,"SELECT q.requisition_id,q.rfq_id,q.supplier,q.currency,q.valid_until,q.total_minor,r.organization,q.number FROM purchase_supplier_quotes q JOIN purchase_rfqs r ON r.tenant=q.tenant AND r.id=q.rfq_id WHERE q.tenant=$1 AND q.id=$2",[t,id]);
   if(q.length!=1)throw new PurchaseForbidden;
   auto a=q[0];auto req=source(f[3],f[4],a[0],revision,true);
   auto org=req[0];
   if(org!=a[6]||!f[0].allows(Resource(t,org,id))||!f[1].allows(Resource(t,org,id))||!f[2].allows(Resource(t,org,a[1]))||!f[5].allows(Resource(t,org,orderId))||!f[6].allows(Resource(t,org,a[2])))throw new PurchaseForbidden;
   o.created=Clock.currTime.toUnixTime();if(o.created>=to!long(a[4]))throw new PurchaseConflict;
   auto c=db.scopedQuery(t,"SELECT name FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$3 AND status='active' AND partner_role IN ('supplier','both') FOR SHARE",[t,a[2],org]);if(c.length!=1)throw new PurchaseConflict;
   o.id=orderId;o.organization=org;o.supplier=a[2];o.supplierName=c[0][0];o.currency=a[3];o.requisitionId=a[0];o.supplierQuoteId=id;o.awardReason=reason;
   auto rows=db.scopedQuery(t,"SELECT d.line_no,d.product,d.quantity,d.unit,q.amount_minor,q.lead_days FROM purchase_requisition_lines d JOIN purchase_supplier_quote_lines q ON q.tenant=d.tenant AND q.requisition_id=d.requisition_id AND q.line_no=d.line_no AND q.quantity=d.quantity WHERE d.tenant=$1 AND d.requisition_id=$2 AND q.quote_id=$3 ORDER BY d.line_no",[t,a[0],id]);
   auto count=db.scopedQuery(t,"SELECT count(*) FROM purchase_requisition_lines WHERE tenant=$1 AND requisition_id=$2",[t,a[0]]);if(!rows.length||rows.length!=to!size_t(count[0][0]))throw new PurchaseConflict;
   foreach(i,l;rows){
    if(to!size_t(l[0])!=i+1)throw new PurchaseConflict;
    auto p=db.scopedQuery(t,"SELECT number,name,unit,organization FROM pim_products WHERE tenant=$1 AND id=$2 AND status='active' FOR SHARE",[t,l[1]]);if(p.length!=1||p[0][2]!=l[3])throw new PurchaseConflict;
    auto resource=Resource(t,p[0][3],l[1]);if(!f[7].allows(resource)||!f[8].allows(resource))throw new PurchaseForbidden;
    auto s=db.scopedQuery(t,"SELECT id,sku,minimum FROM pim_suppliers WHERE tenant=$1 AND product=$2 AND partner=$3 AND minimum<=$4 FOR SHARE",[t,l[1],o.supplier,l[2]]);if(s.length!=1)throw new PurchaseConflict;
    o.lines~=PurchaseLine(l[1],p[0][0],p[0][1],l[3],"",s[0][0],s[0][1],to!long(l[2]),to!long(l[4]),to!long(l[5]),to!long(s[0][2]),0,0,0);
   }
   auto total=o.total();if(total!=to!long(a[5]))throw new PurchaseConflict;
   if(Clock.currTime.toUnixTime()>=to!long(a[4]))throw new PurchaseConflict;
   o.number="PO-"~to!string(numbers.next(t,"purchase_order"));
   db.scopedQuery(t,"INSERT INTO purchase_orders(tenant,id,number,organization,supplier,supplier_name,currency,created,total_minor,requisition_id,supplier_quote_id,award_reason) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)",[t,o.id,o.number,org,o.supplier,o.supplierName,o.currency,to!string(o.created),to!string(total),o.requisitionId,id,reason]);
   foreach(i,l;o.lines)db.scopedQuery(t,"INSERT INTO purchase_order_lines(tenant,order_id,line_no,supplier,product,product_number,product_name,unit,price_id,relation_id,supplier_sku,quantity,amount_minor,lead_days,minimum) VALUES($1,$2,$3,$4,$5,$6,$7,$8,NULL,$9,$10,$11,$12,$13,$14)",[t,o.id,to!string(i+1),o.supplier,l.product,l.number,l.name,l.unit,l.relationId,l.supplierSku,to!string(l.quantity),to!string(l.amountMinor),to!string(l.leadDays),to!string(l.minimum)]);
   if(db.scopedQuery(t,"UPDATE purchase_requisitions SET status='converted',version=version+1 WHERE tenant=$1 AND id=$2 AND status='approved' AND version=$3 RETURNING id",[t,o.requisitionId,to!string(revision)]).length!=1)throw new PurchaseConflict;
   foreach(action;["purchase.order.created","purchase.requisition.converted","purchase.supplierquote.awarded"]){
    db.scopedQuery(t,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[t,actor,action,"business","committed",correlation,to!string(o.created)]);
    string[string] payload=["id":o.id,"number":o.number,"orderId":o.id,"orderNumber":o.number,"requisitionId":o.requisitionId,"supplierQuoteId":id];
    if(action=="purchase.requisition.converted"){payload["id"]=o.requisitionId;payload["number"]=req[1];}
    if(action=="purchase.supplierquote.awarded"){payload["id"]=id;payload["number"]=a[7];}
    events.append(IntegrationEvent(randomUUID().toString(),t,action~".v1",JSONValue(payload).toString()));
   }
  });return o;
 }
}
