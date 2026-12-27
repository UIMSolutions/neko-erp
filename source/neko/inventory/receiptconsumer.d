module neko.inventory.receiptconsumer;
import neko.persistence.adapters.postgres;
import neko.inventory.model : ReceiptMovementId, receiptMovementIdentity;
import std.algorithm : canFind;
import neko.events.application.ports;
import neko.events.domain.model;
import neko.events.adapters.postgres : PostgresEvents;
import neko.numberranges.adapters.postgres;
import std.json : parseJSON, JSONValue;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.exception : enforce;
final class InventoryReceiptConsumer : EventHandler {
 private Postgres db;
 this(Postgres d){db=d;}
 void handle(IntegrationEvent event){
  enforce(db.hasTransaction,"receipt_transaction_required");
  auto payload=parseJSON(event.payload);
  if("inventory" !in payload){ // pre-041 events remain receipt-only
   enforce(!db.scopedQuery(event.tenant,"SELECT receipt_id FROM inventory_receipt_targets WHERE tenant=$1 AND receipt_id=$2",[event.tenant,payload["id"].str]).length,"receipt_marker_missing");return;
  }
  enforce(payload["inventory"].str=="v1","receipt_inventory_version");
  auto tenant=event.tenant;auto id=payload["id"].str;auto orderId=payload["orderId"].str;
  auto target=db.scopedQuery(tenant,"SELECT t.warehouse_id,t.location_id,t.actor,t.correlation,h.number FROM inventory_receipt_targets t JOIN purchase_receipts h ON h.tenant=t.tenant AND h.id=t.receipt_id WHERE t.tenant=$1 AND t.receipt_id=$2 AND h.order_id=$3 AND h.status='posted' AND t.event_id=$4",[tenant,id,orderId,event.id]);
  enforce(target.length==1,"receipt_target_missing");auto t=target[0];
  auto lockRows=db.scopedQuery(tenant,"SELECT id FROM inventory_locations WHERE tenant=$1 AND warehouse_id=$2 AND id=$3 FOR UPDATE",[tenant,t[0],t[1]]);
  enforce(lockRows.length==1,"receipt_location_missing");
  auto lines=db.scopedQuery(tenant,"SELECT r.line_no,r.quantity,o.product,o.product_name,o.unit FROM purchase_receipt_lines r JOIN purchase_order_lines o ON o.tenant=r.tenant AND o.order_id=r.order_id AND o.line_no=r.line_no WHERE r.tenant=$1 AND r.receipt_id=$2 ORDER BY r.line_no",[tenant,id]);
  enforce(lines.length>0,"receipt_lines_missing");
  // Validate persisted document positions against the tenant-scoped domain key before any posting or replay.
  ReceiptMovementId[] keys;
  foreach(l;lines){auto key=receiptMovementIdentity(tenant,id,to!long(l[0]));enforce(key.isAssigned&&!keys.canFind(key),"receipt_invalid_line_identity");keys~=key;}
  auto prior=db.scopedQuery(tenant,"SELECT receipt_line,quantity,product,product_name,unit FROM inventory_movements WHERE tenant=$1 AND receipt_id=$2 ORDER BY receipt_line",[tenant,id]);
  if(prior.length){enforce(prior==lines,"receipt_ledger_mismatch");foreach(i,l;prior)enforce(receiptMovementIdentity(tenant,id,to!long(l[0]))==keys[i],"receipt_ledger_mismatch");return;}
  auto numbers=new PostgresNumberRange(db);auto writer=new PostgresEvents(db,null);
  auto now=to!string(Clock.currTime.toUnixTime());
  foreach(l;lines){auto movement=randomUUID().toString();auto number="SM-"~to!string(numbers.next(tenant,"inventory_movement"));
   db.scopedQuery(tenant,"INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created,receipt_id,receipt_line) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)",[tenant,movement,number,t[0],t[1],l[2],l[3],l[4],l[1],"Purchase receipt "~t[4],now,id,l[0]]);
   db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,t[2],"inventory.movement.posted","business","committed",t[3],now]);
   writer.append(IntegrationEvent.fromUuid(randomUUID(),tenant,"inventory.movement.posted.v1",JSONValue(["id":movement,"number":number,"receiptId":id]).toString()));
  }
 }
}
