module neko.inventory.shipmentconsumer;
import neko.persistence.adapters.postgres;
import neko.inventory.model : ReservationId, reservationIdentity;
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
final class InventoryShipmentConsumer : EventHandler {
 private Postgres db;
 this(Postgres d){db=d;}
 void handle(IntegrationEvent event){
  enforce(db.hasTransaction,"shipment_transaction_required");
  auto payload=parseJSON(event.payload);auto tenant=event.tenant;auto id=payload["id"].str;
  if("inventory" !in payload){enforce(!db.scopedQuery(tenant,"SELECT delivery_id FROM inventory_shipment_targets WHERE tenant=$1 AND delivery_id=$2",[tenant,id]).length,"shipment_marker_missing");return;}
  enforce(payload["inventory"].str=="v1","shipment_inventory_version");
  auto target=db.scopedQuery(tenant,"SELECT t.actor,t.correlation,h.number FROM inventory_shipment_targets t JOIN sales_deliveries h ON h.tenant=t.tenant AND h.id=t.delivery_id WHERE t.tenant=$1 AND t.delivery_id=$2 AND t.event_id=$3 AND h.order_id=$4 AND h.status='shipped' FOR UPDATE OF h",[tenant,id,event.id,payload["orderId"].str]);
  enforce(target.length==1,"shipment_target_missing");auto t=target[0];
  auto lines=db.scopedQuery(tenant,"SELECT r.line_no,r.warehouse_id,r.location_id,r.product,o.product_name,o.unit,-r.quantity,r.state FROM inventory_delivery_reservations r JOIN sales_delivery_lines d ON d.tenant=r.tenant AND d.delivery_id=r.delivery_id AND d.line_no=r.line_no JOIN sales_order_lines o ON o.tenant=d.tenant AND o.order_id=d.order_id AND o.line_no=d.line_no WHERE r.tenant=$1 AND r.delivery_id=$2 ORDER BY r.warehouse_id,r.location_id,r.product,r.line_no",[tenant,id]);
  enforce(lines.length>0,"shipment_lines_missing");
  // Validate persisted document positions against the tenant-scoped domain key before any posting or replay.
  ReservationId[] keys;
  foreach(l;lines){auto key=reservationIdentity(tenant,id,to!long(l[0]));enforce(key.isAssigned&&!keys.canFind(key),"shipment_invalid_line_identity");keys~=key;}
  auto prior=db.scopedQuery(tenant,"SELECT delivery_line,warehouse_id,location_id,product,product_name,unit,quantity FROM inventory_movements WHERE tenant=$1 AND delivery_id=$2 ORDER BY warehouse_id,location_id,product,delivery_line",[tenant,id]);
  if(prior.length){enforce(prior.length==lines.length,"shipment_ledger_mismatch");foreach(i,l;lines)enforce(reservationIdentity(tenant,id,to!long(prior[i][0]))==keys[i]&&l[0..7]==prior[i]&&l[7]=="consumed","shipment_ledger_mismatch");return;}
  auto numbers=new PostgresNumberRange(db);auto writer=new PostgresEvents(db,null);auto now=to!string(Clock.currTime.toUnixTime());
  // Acquire all location locks before number ranges or balance rows.
  foreach(l;lines){enforce(l[7]=="active","shipment_reservation_state");enforce(db.scopedQuery(tenant,"SELECT id FROM inventory_locations WHERE tenant=$1 AND warehouse_id=$2 AND id=$3 FOR UPDATE",[tenant,l[1],l[2]]).length==1,"shipment_location_missing");}
  foreach(l;lines){auto movement=randomUUID().toString();auto number="SM-"~to!string(numbers.next(tenant,"inventory_movement"));
   db.scopedQuery(tenant,"INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created,delivery_id,delivery_line) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)",[tenant,movement,number,l[1],l[2],l[3],l[4],l[5],l[6],"Sales delivery "~t[2],now,id,l[0]]);
   db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,t[0],"inventory.movement.posted","business","committed",t[1],now]);
   writer.append(IntegrationEvent.fromUuid(randomUUID(),tenant,"inventory.movement.posted.v1",JSONValue(["id":movement,"number":number,"deliveryId":id]).toString()));
  }
 }
}
