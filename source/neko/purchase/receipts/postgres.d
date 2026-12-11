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
  foreach(r;db.scopedQuery(read.tenant,"SELECT id,number,created,status,version,cancellation_reason FROM purchase_receipts WHERE tenant=$1 AND order_id=$2 ORDER BY created DESC,id LIMIT 100",[read.tenant,id])){GoodsReceipt d;d.id=r[0];d.number=r[1];d.orderId=id;d.created=to!long(r[2]);d.status=r[3];d.revision=to!long(r[4]);d.reason=r[5];foreach(l;db.scopedQuery(read.tenant,"SELECT line_no,quantity FROM purchase_receipt_lines WHERE tenant=$1 AND receipt_id=$2 ORDER BY line_no",[read.tenant,d.id]))d.lines~=GoodsReceiptLine(to!long(l[0]),to!long(l[1]));result~=d;}return result;
 }
 void transition(AccessFilter read,AccessFilter orderRead,AccessFilter write,string orderId,string id,string target,long revision,string reason,string correlation){
  validateGoodsReceiptTransition(orderId,id,target,revision,reason);if(write.tenant!=read.tenant||write.actor!=read.actor||!write.actor.length||!correlation.length)throw new GoodsReceiptForbidden;
  db.transaction({auto p=parent(read,orderRead,orderId,true);if(!write.allows(Resource(write.tenant,p[0],orderId)))throw new GoodsReceiptForbidden;if(p[1]!="released")throw new GoodsReceiptConflict;
   auto rows=db.scopedQuery(write.tenant,"SELECT status,version,number FROM purchase_receipts WHERE tenant=$1 AND order_id=$2 AND id=$3 FOR UPDATE",[write.tenant,orderId,id]);
   if(rows.length!=1||to!long(rows[0][1])!=revision||!validGoodsReceiptTransition(rows[0][0],target))throw new GoodsReceiptConflict;
   auto changed=db.scopedQuery(write.tenant,"UPDATE purchase_receipts SET status=$4,version=version+1,cancellation_reason=$5 WHERE tenant=$1 AND order_id=$2 AND id=$3 AND version=$6 AND status=$7 RETURNING id",[write.tenant,orderId,id,target,reason,to!string(revision),rows[0][0]]);if(changed.length!=1)throw new GoodsReceiptConflict;
   auto event="purchase.receipt."~target;auto now=Clock.currTime.toUnixTime();
   db.scopedQuery(write.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[write.tenant,write.actor,event,"business","committed",correlation,to!string(now)]);
   events.append(IntegrationEvent(randomUUID().toString(),write.tenant,event~".v1",JSONValue(["id":id,"number":rows[0][2],"orderId":orderId]).toString()));
  });
 }
 GoodsReceipt create(AccessFilter read,AccessFilter orderRead,AccessFilter write,GoodsReceipt d,string correlation){
  validateGoodsReceipt(d.orderId,d.lines);if(write.tenant!=read.tenant||write.actor!=read.actor||!write.actor.length||!correlation.length)throw new GoodsReceiptForbidden;
  db.transaction({auto p=parent(read,orderRead,d.orderId,true);if(!write.allows(Resource(write.tenant,p[0],d.orderId)))throw new GoodsReceiptForbidden;if(p[1]!="released")throw new GoodsReceiptConflict;
   auto available=quantities(write.tenant,d.orderId);foreach(l;d.lines){bool found;foreach(a;available)if(a.lineNo==l.lineNo){found=true;if(l.quantity>a.remaining)throw new GoodsReceiptConflict;break;}if(!found)throw new InvalidGoodsReceipt;}
   d.created=Clock.currTime.toUnixTime();d.number="GR-"~to!string(numbers.next(write.tenant,"purchase_receipt"));
   db.scopedQuery(write.tenant,"INSERT INTO purchase_receipts(tenant,id,number,order_id,created) VALUES($1,$2,$3,$4,$5)",[write.tenant,d.id,d.number,d.orderId,to!string(d.created)]);
   foreach(l;d.lines)db.scopedQuery(write.tenant,"INSERT INTO purchase_receipt_lines(tenant,receipt_id,order_id,line_no,quantity) VALUES($1,$2,$3,$4,$5)",[write.tenant,d.id,d.orderId,to!string(l.lineNo),to!string(l.quantity)]);
   db.scopedQuery(write.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[write.tenant,write.actor,"purchase.receipt.created","business","committed",correlation,to!string(d.created)]);
   events.append(IntegrationEvent(randomUUID().toString(),write.tenant,"purchase.receipt.created.v1",JSONValue(["id":d.id,"number":d.number,"orderId":d.orderId]).toString()));
  });return d;
 }
}
