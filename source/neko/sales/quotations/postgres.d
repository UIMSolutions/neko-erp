module neko.sales.quotations.postgres;
import neko.sales.domain.model;
import neko.money.domain.model : InvalidCalculation;
import neko.sales.quotations.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresQuotations : QuotationStore {
 private Postgres db; private PostgresNumberRange numbers; private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 SalesOrder[] list(AccessFilter f){SalesOrder[] result;if(!f.granted||!f.tenant.length)return result;
  foreach(org;f.organizations)foreach(r;db.scopedQuery(f.tenant,"SELECT id,number,organization,customer,customer_name,currency,created,valid_until,status,version,issuer,billing_address,shipping_address FROM sales_quotations WHERE tenant=$1 AND organization=$2 ORDER BY created DESC,id LIMIT 100",[f.tenant,org])){
   if(!f.allows(Resource(f.tenant,r[2],r[0])))continue;
   SalesOrder o;o.id=r[0];o.number=r[1];o.organization=r[2];o.customer=r[3];o.customerName=r[4];o.currency=r[5];o.created=to!long(r[6]);o.validUntil=to!long(r[7]);o.status=r[8];o.revision=to!long(r[9]);
   o.addresses=DocumentAddresses(r[10],r[11],r[12]);
   foreach(l;db.scopedQuery(f.tenant,"SELECT product,product_number,product_name,unit,price_id,quantity,amount_minor,tax_code,tax_starts,tax_bps,discount_bps FROM sales_quotation_lines WHERE tenant=$1 AND order_id=$2 ORDER BY line_no",[f.tenant,o.id]))o.lines~=OrderLine(l[0],l[1],l[2],l[3],l[4],to!long(l[5]),to!long(l[6]),0,0,l[7],to!long(l[8]),to!long(l[9]),to!long(l[10]));
   result~=o;
  }return result;
 }
 string transition(AccessFilter read,AccessFilter write,AccessFilter orderCreate,string id,string target,long revision,string orderId,string correlation){
  import std.datetime : Clock;
  string number;auto tenant=write.tenant;
  if(!tenant.length||!write.actor.length||!correlation.length)throw new OrderForbidden;
  db.transaction({
   auto rows=db.scopedQuery(tenant,"SELECT organization,number,status,version,valid_until,customer FROM sales_quotations WHERE tenant=$1 AND id=$2 FOR UPDATE",[tenant,id]);
   if(rows.length!=1)throw new OrderForbidden;
   auto r=rows[0];auto resource=Resource(tenant,r[0],id);
   if(!read.allows(resource)||!write.allows(resource))throw new OrderForbidden;
   auto now=Clock.currTime.toUnixTime();
   if(to!long(r[3])!=revision||!((r[2]=="draft"&&target=="released")||(r[2]=="released"&&(target=="rejected"||target=="converted"))))throw new OrderConflict;
   if(target!="rejected"&&now>=to!long(r[4]))throw new OrderConflict;
   if(target=="converted"){
    if(!orderCreate.allows(Resource(tenant,r[0])))throw new OrderForbidden;
    if(db.scopedQuery(tenant,"SELECT id FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$3 AND status='active' AND partner_role IN ('customer','both') FOR SHARE",[tenant,r[5],r[0]]).length!=1)throw new OrderConflict;
    auto lines=db.scopedQuery(tenant,"SELECT product FROM sales_quotation_lines WHERE tenant=$1 AND order_id=$2 ORDER BY product",[tenant,id]);
    if(!lines.length)throw new OrderConflict;
    foreach(l;lines)if(db.scopedQuery(tenant,"SELECT id FROM pim_products WHERE tenant=$1 AND id=$2 AND status='active' FOR SHARE",[tenant,l[0]]).length!=1)throw new OrderConflict;
    number="SO-"~to!string(numbers.next(tenant,"sales_order"));
    db.scopedQuery(tenant,"INSERT INTO sales_orders(tenant,id,number,organization,customer,customer_name,currency,created,total_minor,quotation_id,issuer,billing_address,shipping_address) SELECT tenant,$3,$4,organization,customer,customer_name,currency,$5,total_minor,id,issuer,billing_address,shipping_address FROM sales_quotations WHERE tenant=$1 AND id=$2",[tenant,id,orderId,number,to!string(now)]);
    db.scopedQuery(tenant,"INSERT INTO sales_order_lines(tenant,order_id,line_no,product,product_number,product_name,unit,price_id,quantity,amount_minor,tax_code,tax_starts,tax_bps,discount_bps) SELECT tenant,$3,line_no,product,product_number,product_name,unit,price_id,quantity,amount_minor,tax_code,tax_starts,tax_bps,discount_bps FROM sales_quotation_lines WHERE tenant=$1 AND order_id=$2",[tenant,id,orderId]);
    events.append(IntegrationEvent(randomUUID().toString(),tenant,"sales.order.created.v1",JSONValue(["id":orderId,"number":number]).toString()));
   }
   if(db.scopedQuery(tenant,"UPDATE sales_quotations SET status=$3,version=version+1 WHERE tenant=$1 AND id=$2 AND version=$4 AND status=$5 RETURNING id",[tenant,id,target,to!string(revision),r[2]]).length!=1)throw new OrderConflict;
   auto action="sales.quotation."~target;
   db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,write.actor,action,"business","committed",correlation,to!string(now)]);
   events.append(IntegrationEvent(randomUUID().toString(),tenant,action~".v1",JSONValue(["id":id,"number":r[1],"orderNumber":number]).toString()));
  });return number;
 }
 SalesOrder create(string tenant,SalesOrder o,string actor,string correlation){
  o.addresses.validate();auto total=o.total();if(!tenant.length||!actor.length||!correlation.length)throw new OrderForbidden;
  db.transaction({
   if(db.scopedQuery(tenant,"SELECT id FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$3 AND version=$4 AND status='active' AND partner_role IN ('customer','both') FOR SHARE",[tenant,o.customer,o.organization,to!string(o.customerVersion)]).length!=1)throw new OrderConflict;
   foreach(l;o.lines){
    if(db.scopedQuery(tenant,"SELECT id FROM pim_products WHERE tenant=$1 AND id=$2 AND version=$3 AND status='active' FOR SHARE",[tenant,l.product,to!string(l.productVersion)]).length!=1)throw new OrderConflict;
    if(db.scopedQuery(tenant,"SELECT id FROM pim_prices WHERE tenant=$1 AND product=$2 AND id=$3 AND version=$4 AND kind='sales' AND currency=$5 AND amount_minor=$6 AND minimum<=$7 AND starts<=$8 AND (ends=0 OR ends>$8) FOR SHARE",[tenant,l.product,l.priceId,to!string(l.priceVersion),o.currency,to!string(l.amountMinor),to!string(l.quantity),to!string(o.created)]).length!=1)throw new OrderConflict;
   }
   if(o.calculated()){
    auto rates=db.scopedQuery(tenant,"SELECT starts,rate_bps FROM neko_tax_rates WHERE tenant=$1 AND code=$2 AND starts<=$3 ORDER BY starts DESC LIMIT 1",[tenant,o.lines[0].taxCode,to!string(o.created)]);
    if(rates.length!=1)throw new InvalidOrder;
    foreach(ref l;o.lines){l.taxStarts=to!long(rates[0][0]);l.taxBps=to!long(rates[0][1]);}
    try{o.calculation();}catch(InvalidCalculation){throw new InvalidOrder;}
   }
   o.number="QT-"~to!string(numbers.next(tenant,"sales_quotation"));
   db.scopedQuery(tenant,"INSERT INTO sales_quotations(tenant,id,number,organization,customer,customer_name,currency,created,total_minor,valid_until,issuer,billing_address,shipping_address) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)",[tenant,o.id,o.number,o.organization,o.customer,o.customerName,o.currency,to!string(o.created),to!string(total),to!string(o.validUntil),o.addresses.issuer,o.addresses.billingAddress,o.addresses.shippingAddress]);
   foreach(i,l;o.lines)db.scopedQuery(tenant,"INSERT INTO sales_quotation_lines(tenant,order_id,line_no,product,product_number,product_name,unit,price_id,quantity,amount_minor,tax_code,tax_starts,tax_bps,discount_bps) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)",[tenant,o.id,to!string(i+1),l.product,l.number,l.name,l.unit,l.priceId,to!string(l.quantity),to!string(l.amountMinor),l.taxCode,to!string(l.taxStarts),to!string(l.taxBps),to!string(l.discountBps)]);
   db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"sales.quotation.created","business","committed",correlation,to!string(o.created)]);
   events.append(IntegrationEvent(randomUUID().toString(),tenant,"sales.quotation.created.v1",JSONValue(["id":o.id,"number":o.number]).toString()));
  });return o;
 }
}
