module neko.sales.adapters.postgres;
import neko.sales.domain.model;
import neko.money.domain.model : InvalidCalculation;
import neko.sales.application.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresOrders : OrderStore {
 private Postgres db; private PostgresNumberRange numbers; private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 SalesOrder[] list(AccessFilter f){SalesOrder[] result;if(!f.granted||!f.tenant.length)return result;
  foreach(org;f.organizations)foreach(r;db.scopedQuery(f.tenant,"SELECT id,number,organization,customer,customer_name,currency,created,status,version,cancellation_reason,issuer,billing_address,shipping_address FROM sales_orders WHERE tenant=$1 AND organization=$2 ORDER BY created DESC,id LIMIT 100",[f.tenant,org])){
   if(!f.allows(Resource(f.tenant,r[2],r[0])))continue;
   SalesOrder o;o.id=r[0];o.number=r[1];o.organization=r[2];o.customer=r[3];o.customerName=r[4];o.currency=r[5];o.created=to!long(r[6]);o.status=r[7];o.revision=to!long(r[8]);o.cancellationReason=r[9];
   o.addresses=DocumentAddresses(r[10],r[11],r[12]);
   foreach(l;db.scopedQuery(f.tenant,"SELECT product,product_number,product_name,unit,price_id,quantity,amount_minor,tax_code,tax_starts,tax_bps,discount_bps FROM sales_order_lines WHERE tenant=$1 AND order_id=$2 ORDER BY line_no",[f.tenant,o.id]))o.lines~=OrderLine(l[0],l[1],l[2],l[3],l[4],to!long(l[5]),to!long(l[6]),0,0,l[7],to!long(l[8]),to!long(l[9]),to!long(l[10]));
   result~=o;
  }return result;
 }
 void transition(AccessFilter f,string id,string target,string reason,long revision,string correlation){
  validateOrderTransition(target,reason,revision);if(!f.granted||!f.tenant.length||!f.actor.length||!correlation.length)throw new OrderForbidden;
  db.transaction({
   auto rows=db.scopedQuery(f.tenant,"SELECT organization,number FROM sales_orders WHERE tenant=$1 AND id=$2 FOR UPDATE",[f.tenant,id]);
   if(rows.length!=1||!f.allows(Resource(f.tenant,rows[0][0],id)))throw new OrderForbidden;
   if(db.scopedQuery(f.tenant,"UPDATE sales_orders SET status=$3,cancellation_reason=$4,version=version+1 WHERE tenant=$1 AND id=$2 AND version=$5 AND status='draft' AND organization=$6 RETURNING id",[f.tenant,id,target,reason,to!string(revision),rows[0][0]]).length!=1)throw new OrderConflict;
   import std.datetime : Clock;
   auto action="sales.order."~target;
   db.scopedQuery(f.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[f.tenant,f.actor,action,"business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);
   events.append(IntegrationEvent(randomUUID().toString(),f.tenant,action~".v1",JSONValue(["id":id,"number":rows[0][1]]).toString()));
  });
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
   o.number="SO-"~to!string(numbers.next(tenant,"sales_order"));
   db.scopedQuery(tenant,"INSERT INTO sales_orders(tenant,id,number,organization,customer,customer_name,currency,created,total_minor,issuer,billing_address,shipping_address) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)",[tenant,o.id,o.number,o.organization,o.customer,o.customerName,o.currency,to!string(o.created),to!string(total),o.addresses.issuer,o.addresses.billingAddress,o.addresses.shippingAddress]);
   foreach(i,l;o.lines)db.scopedQuery(tenant,"INSERT INTO sales_order_lines(tenant,order_id,line_no,product,product_number,product_name,unit,price_id,quantity,amount_minor,tax_code,tax_starts,tax_bps,discount_bps) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)",[tenant,o.id,to!string(i+1),l.product,l.number,l.name,l.unit,l.priceId,to!string(l.quantity),to!string(l.amountMinor),l.taxCode,to!string(l.taxStarts),to!string(l.taxBps),to!string(l.discountBps)]);
   db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"sales.order.created","business","committed",correlation,to!string(o.created)]);
   events.append(IntegrationEvent(randomUUID().toString(),tenant,"sales.order.created.v1",JSONValue(["id":o.id,"number":o.number]).toString()));
  });return o;
 }
}
