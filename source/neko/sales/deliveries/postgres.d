module neko.sales.deliveries.postgres;
import neko.sales.deliveries.model;
import neko.sales.deliveries.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresDeliveries : DeliveryStore {
 private Postgres db;private PostgresNumberRange numbers;private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 private string[] parent(AccessFilter read,AccessFilter orderRead,string id,bool lock=false){
  if(!read.tenant.length||read.tenant!=orderRead.tenant)throw new DeliveryForbidden;
  auto rows=db.scopedQuery(read.tenant,"SELECT organization,status,shipping_address FROM sales_orders WHERE tenant=$1 AND id=$2"~(lock?" FOR UPDATE":""),[read.tenant,id]);
  if(rows.length!=1||!read.allows(Resource(read.tenant,rows[0][0],id))||!orderRead.allows(Resource(read.tenant,rows[0][0],id)))throw new DeliveryForbidden;return rows[0];
 }
 private RemainingLine[] quantities(string tenant,string id){RemainingLine[] result;
  foreach(r;db.scopedQuery(tenant,"SELECT l.line_no,l.quantity,l.quantity-COALESCE((SELECT SUM(d.quantity) FROM sales_delivery_lines d JOIN sales_deliveries h ON h.tenant=d.tenant AND h.id=d.delivery_id AND h.order_id=d.order_id WHERE h.status<>'cancelled' AND d.tenant=l.tenant AND d.order_id=l.order_id AND d.line_no=l.line_no),0),l.product_name,l.unit FROM sales_order_lines l WHERE l.tenant=$1 AND l.order_id=$2 ORDER BY l.line_no",[tenant,id]))result~=RemainingLine(to!long(r[0]),to!long(r[1]),to!long(r[2]),r[3],r[4]);return result;
 }
 RemainingLine[] remaining(AccessFilter read,AccessFilter orderRead,string id){parent(read,orderRead,id);return quantities(read.tenant,id);}
 Delivery[] list(AccessFilter read,AccessFilter orderRead,string id){parent(read,orderRead,id);Delivery[] result;
  foreach(r;db.scopedQuery(read.tenant,"SELECT id,number,created,shipping_address,status,version,cancellation_reason FROM sales_deliveries WHERE tenant=$1 AND order_id=$2 ORDER BY created DESC,id LIMIT 100",[read.tenant,id])){Delivery d;d.id=r[0];d.number=r[1];d.orderId=id;d.created=to!long(r[2]);d.shippingAddress=r[3];d.status=r[4];d.revision=to!long(r[5]);d.reason=r[6];foreach(l;db.scopedQuery(read.tenant,"SELECT line_no,quantity FROM sales_delivery_lines WHERE tenant=$1 AND delivery_id=$2 ORDER BY line_no",[read.tenant,d.id]))d.lines~=DeliveryLine(to!long(l[0]),to!long(l[1]));result~=d;}return result;
 }
 void transition(AccessFilter read,AccessFilter orderRead,AccessFilter write,string orderId,string id,string target,long revision,string reason,string correlation){
  validateDeliveryTransition(orderId,id,target,revision,reason);if(write.tenant!=read.tenant||!write.actor.length||!correlation.length)throw new DeliveryForbidden;
  db.transaction({auto p=parent(read,orderRead,orderId,true);if(!write.allows(Resource(write.tenant,p[0],orderId)))throw new DeliveryForbidden;if(p[1]!="released")throw new DeliveryConflict;
   auto rows=db.scopedQuery(write.tenant,"SELECT status,version,number FROM sales_deliveries WHERE tenant=$1 AND order_id=$2 AND id=$3 FOR UPDATE",[write.tenant,orderId,id]);
   if(rows.length!=1||to!long(rows[0][1])!=revision||!validDeliveryTransition(rows[0][0],target))throw new DeliveryConflict;
   auto changed=db.scopedQuery(write.tenant,"UPDATE sales_deliveries SET status=$4,version=version+1,cancellation_reason=$5 WHERE tenant=$1 AND order_id=$2 AND id=$3 AND version=$6 AND status=$7 RETURNING id",[write.tenant,orderId,id,target,reason,to!string(revision),rows[0][0]]);if(changed.length!=1)throw new DeliveryConflict;
   auto event="sales.delivery."~target;auto now=Clock.currTime.toUnixTime();
   db.scopedQuery(write.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[write.tenant,write.actor,event,"business","committed",correlation,to!string(now)]);
   events.append(IntegrationEvent(randomUUID().toString(),write.tenant,event~".v1",JSONValue(["id":id,"number":rows[0][2],"orderId":orderId]).toString()));
  });
 }
 Delivery create(AccessFilter read,AccessFilter orderRead,AccessFilter write,Delivery d,string correlation){
  validateDelivery(d.orderId,d.lines);if(write.tenant!=read.tenant||!write.actor.length||!correlation.length)throw new DeliveryForbidden;
  db.transaction({auto p=parent(read,orderRead,d.orderId,true);if(!write.allows(Resource(write.tenant,p[0],d.orderId)))throw new DeliveryForbidden;if(p[1]!="released")throw new DeliveryConflict;
   auto available=quantities(write.tenant,d.orderId);foreach(l;d.lines){bool found;foreach(a;available)if(a.lineNo==l.lineNo){found=true;if(l.quantity>a.remaining)throw new DeliveryConflict;break;}if(!found)throw new InvalidDelivery;}
   d.shippingAddress=p[2];d.created=Clock.currTime.toUnixTime();d.number="DN-"~to!string(numbers.next(write.tenant,"sales_delivery"));
   db.scopedQuery(write.tenant,"INSERT INTO sales_deliveries(tenant,id,number,order_id,created,shipping_address) VALUES($1,$2,$3,$4,$5,$6)",[write.tenant,d.id,d.number,d.orderId,to!string(d.created),d.shippingAddress]);
   foreach(l;d.lines)db.scopedQuery(write.tenant,"INSERT INTO sales_delivery_lines(tenant,delivery_id,order_id,line_no,quantity) VALUES($1,$2,$3,$4,$5)",[write.tenant,d.id,d.orderId,to!string(l.lineNo),to!string(l.quantity)]);
   db.scopedQuery(write.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[write.tenant,write.actor,"sales.delivery.created","business","committed",correlation,to!string(d.created)]);
   events.append(IntegrationEvent(randomUUID().toString(),write.tenant,"sales.delivery.created.v1",JSONValue(["id":d.id,"number":d.number,"orderId":d.orderId]).toString()));
  });return d;
 }
}
