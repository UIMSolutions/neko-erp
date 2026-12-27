module neko.purchase.receipts.postgres;
import neko.purchase.receipts.model;
import neko.purchase.receipts.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresReceipts : GoodsReceiptStore {
 private Postgres db;private PostgresNumberRange numbers;private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 private string[] parent(AccessFilter read,AccessFilter orderRead,string id,bool lock=false){
  if(!read.tenant.length||read.tenant!=orderRead.tenant||read.actor!=orderRead.actor)throw new GoodsReceiptForbidden;
  auto rows=db.scopedQuery(read.tenant,"SELECT organization,status FROM purchase_orders WHERE tenant=$1 AND id=$2"~(lock?" FOR UPDATE":""),[read.tenant,id]);
  if(rows.length!=1||!read.allows(Resource(read.tenant,rows[0][0],id))||!orderRead.allows(Resource(read.tenant,rows[0][0],id)))throw new GoodsReceiptForbidden;return rows[0];
 }
 private RemainingLine[] quantities(string tenant,string id){RemainingLine[] result;
  foreach(r;db.scopedQuery(tenant,"SELECT l.line_no,l.quantity,l.quantity-COALESCE((SELECT SUM(d.quantity) FROM purchase_receipt_lines d JOIN purchase_receipts h ON h.tenant=d.tenant AND h.id=d.receipt_id AND h.order_id=d.order_id WHERE h.status<>'cancelled' AND d.tenant=l.tenant AND d.order_id=l.order_id AND d.line_no=l.line_no),0),l.product_name,l.unit,COALESCE((SELECT SUM(d.quantity) FROM purchase_receipt_lines d JOIN purchase_receipts h ON h.tenant=d.tenant AND h.id=d.receipt_id AND h.order_id=d.order_id WHERE h.status='posted' AND d.tenant=l.tenant AND d.order_id=l.order_id AND d.line_no=l.line_no),0) FROM purchase_order_lines l WHERE l.tenant=$1 AND l.order_id=$2 ORDER BY l.line_no",[tenant,id]))result~=RemainingLine(to!long(r[0]),to!long(r[1]),to!long(r[2]),r[3],r[4],to!long(r[5]));return result;
 }
 RemainingLine[] remaining(AccessFilter read,AccessFilter orderRead,string id){parent(read,orderRead,id);return quantities(read.tenant,id);}
 GoodsReceipt[] list(AccessFilter read,AccessFilter orderRead,string id){parent(read,orderRead,id);GoodsReceipt[] result;
  foreach(r;db.scopedQuery(read.tenant,"SELECT h.id,h.number,h.created,h.status,h.version,h.cancellation_reason,CASE WHEN t.receipt_id IS NULL THEN 'not_linked' WHEN (SELECT count(*) FROM inventory_movements m WHERE m.tenant=h.tenant AND m.receipt_id=h.id)=(SELECT count(*) FROM purchase_receipt_lines l WHERE l.tenant=h.tenant AND l.receipt_id=h.id) THEN 'posted' WHEN e.failed_at IS NOT NULL THEN 'failed' ELSE 'pending' END FROM purchase_receipts h LEFT JOIN inventory_receipt_targets t ON t.tenant=h.tenant AND t.receipt_id=h.id LEFT JOIN neko_outbox e ON e.tenant=t.tenant AND e.id=t.event_id WHERE h.tenant=$1 AND h.order_id=$2 ORDER BY h.created DESC,h.id LIMIT 100",[read.tenant,id])){GoodsReceipt d;d.id=r[0];d.number=r[1];d.orderId=id;d.created=to!long(r[2]);d.status=r[3];d.revision=to!long(r[4]);d.reason=r[5];d.inventoryStatus=r[6];foreach(l;db.scopedQuery(read.tenant,"SELECT line_no,quantity FROM purchase_receipt_lines WHERE tenant=$1 AND receipt_id=$2 ORDER BY line_no",[read.tenant,d.id]))d.lines~=GoodsReceiptLine(to!long(l[0]),to!long(l[1]));result~=d;}return result;
 }
 void transition(AccessFilter read,AccessFilter orderRead,AccessFilter write,string orderId,string id,string target,long revision,string reason,string correlation,string warehouse,string location,AccessFilter stock,AccessFilter warehouses,AccessFilter locations,AccessFilter products){
  validateGoodsReceiptTransition(orderId,id,target,revision,reason);if(write.tenant!=read.tenant||write.actor!=read.actor||!write.actor.length||!correlation.length)throw new GoodsReceiptForbidden;
  db.transaction({auto p=parent(read,orderRead,orderId,true);if(!write.allows(Resource(write.tenant,p[0],orderId)))throw new GoodsReceiptForbidden;if(p[1]!="released")throw new GoodsReceiptConflict;
   auto rows=db.scopedQuery(write.tenant,"SELECT status,version,number FROM purchase_receipts WHERE tenant=$1 AND order_id=$2 AND id=$3 FOR UPDATE",[write.tenant,orderId,id]);
   if(rows.length!=1||to!long(rows[0][1])!=revision||!validGoodsReceiptTransition(rows[0][0],target))throw new GoodsReceiptConflict;
   auto eventId=randomUUID().toString();
   if(target=="posted"){
    foreach(f;[stock,warehouses,locations,products])if(!f.granted||f.tenant!=write.tenant||f.actor!=write.actor)throw new GoodsReceiptForbidden;
    auto dest=db.scopedQuery(write.tenant,"SELECT w.organization,w.status,l.status,l.kind FROM inventory_warehouses w JOIN inventory_locations l ON l.tenant=w.tenant AND l.warehouse_id=w.id WHERE w.tenant=$1 AND w.id=$2 AND l.id=$3",[write.tenant,warehouse,location]);
    if(dest.length!=1||dest[0][0]!=p[0]||!stock.allows(Resource(write.tenant,p[0],warehouse))||!stock.allows(Resource(write.tenant,p[0],location))||!warehouses.allows(Resource(write.tenant,p[0],warehouse))||!locations.allows(Resource(write.tenant,p[0],warehouse))||!locations.allows(Resource(write.tenant,p[0],location)))throw new GoodsReceiptForbidden;
    if(dest[0][1]!="active"||dest[0][2]!="active"||dest[0][3]=="zone")throw new GoodsReceiptConflict;
    auto lines=db.scopedQuery(write.tenant,"SELECT p.id,p.organization,p.status,p.kind,p.unit,o.unit FROM purchase_receipt_lines r JOIN purchase_order_lines o ON o.tenant=r.tenant AND o.order_id=r.order_id AND o.line_no=r.line_no JOIN pim_products p ON p.tenant=o.tenant AND p.id=o.product WHERE r.tenant=$1 AND r.receipt_id=$2 FOR SHARE OF p",[write.tenant,id]);
    if(!lines.length)throw new GoodsReceiptConflict;
    foreach(l;lines){if(!products.allows(Resource(write.tenant,l[1],l[0])))throw new GoodsReceiptForbidden;if(l[2]!="active"||l[3]=="service"||l[4]!=l[5])throw new GoodsReceiptConflict;}
    db.scopedQuery(write.tenant,"INSERT INTO inventory_receipt_targets(tenant,receipt_id,warehouse_id,location_id,event_id,actor,correlation) VALUES($1,$2,$3,$4,$5,$6,$7)",[write.tenant,id,warehouse,location,eventId,write.actor,correlation]);
   }
   auto changed=db.scopedQuery(write.tenant,"UPDATE purchase_receipts SET status=$4,version=version+1,cancellation_reason=$5 WHERE tenant=$1 AND order_id=$2 AND id=$3 AND version=$6 AND status=$7 RETURNING id",[write.tenant,orderId,id,target,reason,to!string(revision),rows[0][0]]);if(changed.length!=1)throw new GoodsReceiptConflict;
   auto event="purchase.receipt."~target;auto now=Clock.currTime.toUnixTime();
   db.scopedQuery(write.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[write.tenant,write.actor,event,"business","committed",correlation,to!string(now)]);
   events.append(IntegrationEvent(eventId,write.tenant,event~".v1",JSONValue(["id":id,"number":rows[0][2],"orderId":orderId,"inventory":target=="posted"?"v1":""]).toString()));
  });
 }
 GoodsReceipt create(AccessFilter read,AccessFilter orderRead,AccessFilter write,GoodsReceipt d,string correlation){
  validateGoodsReceipt(d.orderId,d.lines);if(write.tenant!=read.tenant||write.actor!=read.actor||!write.actor.length||!correlation.length)throw new GoodsReceiptForbidden;
  db.transaction({auto p=parent(read,orderRead,d.orderId,true);if(!write.allows(Resource(write.tenant,p[0],d.orderId)))throw new GoodsReceiptForbidden;if(p[1]!="released")throw new GoodsReceiptConflict;
   auto available=quantities(write.tenant,d.orderId);foreach(l;d.lines){auto position=l.typedLineNo;if(!position.isAssigned)throw new InvalidGoodsReceipt;bool found;foreach(a;available)if(a.typedLineNo==position){found=true;if(l.quantity>a.remaining)throw new GoodsReceiptConflict;break;}if(!found)throw new InvalidGoodsReceipt;}
   d.created=Clock.currTime.toUnixTime();d.number="GR-"~to!string(numbers.next(write.tenant,"purchase_receipt"));
   db.scopedQuery(write.tenant,"INSERT INTO purchase_receipts(tenant,id,number,order_id,created) VALUES($1,$2,$3,$4,$5)",[write.tenant,d.id,d.number,d.orderId,to!string(d.created)]);
   foreach(l;d.lines)db.scopedQuery(write.tenant,"INSERT INTO purchase_receipt_lines(tenant,receipt_id,order_id,line_no,quantity) VALUES($1,$2,$3,$4,$5)",[write.tenant,d.id,d.orderId,to!string(l.lineNo),to!string(l.quantity)]);
   db.scopedQuery(write.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[write.tenant,write.actor,"purchase.receipt.created","business","committed",correlation,to!string(d.created)]);
   events.append(IntegrationEvent(randomUUID().toString(),write.tenant,"purchase.receipt.created.v1",JSONValue(["id":d.id,"number":d.number,"orderId":d.orderId]).toString()));
  });return d;
 }
}
