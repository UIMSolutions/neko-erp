module neko.inventory.postgres;
import neko.inventory.model;
import neko.inventory.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresInventory : InventoryStore {
 private Postgres db; private PostgresNumberRange numbers; private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 private string stockScope(AccessFilter f,AccessFilter w,AccessFilter l,AccessFilter p,string warehouse,string location,bool lock){
 foreach(x;[w,l,p])if(!x.granted||x.tenant!=f.tenant||x.actor!=f.actor)throw new InventoryForbidden;
 auto org=parent(f,w,warehouse,lock);
 if(!l.allows(Resource(f.tenant,org,warehouse))||!l.allows(Resource(f.tenant,org,location))||!f.allows(Resource(f.tenant,org,location)))throw new InventoryForbidden;
 auto rows=db.scopedQuery(f.tenant,"SELECT status,kind FROM inventory_locations WHERE tenant=$1 AND warehouse_id=$2 AND id=$3"~(lock?" FOR UPDATE":""),[f.tenant,warehouse,location]);
 if(rows.length!=1)throw new InventoryForbidden;
 if(lock&&(rows[0][0]!="active"||rows[0][1]=="zone"))throw new InventoryConflict;
 return org;
 }
 LedgerPage history(AccessFilter f,AccessFilter w,AccessFilter l,AccessFilter p,LedgerQuery q){
 if(!validLedgerQuery(q))throw new InvalidInventory;
 auto org=stockScope(f,w,l,p,q.warehouse,q.location,false);
 LedgerPage result; auto cursorId=q.cursorId; auto cursorTime=q.cursorTime;
 // Scan bounded batches, applying authorization before counting page entries.
 while(true){
 auto rows=db.scopedQuery(f.tenant,"SELECT m.id,m.number,m.product,m.product_name,m.unit,m.reason,m.quantity,m.created,p.organization,COALESCE(m.receipt_id,''),COALESCE(m.receipt_line,0),COALESCE(m.delivery_id,''),COALESCE(m.delivery_line,0) FROM inventory_movements m JOIN pim_products p ON p.tenant=m.tenant AND p.id=m.product WHERE m.tenant=$1 AND m.warehouse_id=$2 AND m.location_id=$3 AND ($4='' OR m.product=$4) AND m.created>=CAST($5 AS BIGINT) AND m.created<CAST($6 AS BIGINT) AND ($7='' OR m.created<CAST($8 AS BIGINT) OR (m.created=CAST($8 AS BIGINT) AND m.id<$7)) ORDER BY m.created DESC,m.id DESC LIMIT 100",[f.tenant,q.warehouse,q.location,q.product,to!string(q.fromTime),to!string(q.toTime),cursorId,to!string(cursorTime)]);
 foreach(r;rows){cursorId=r[0];cursorTime=to!long(r[7]);if(!p.allows(Resource(f.tenant,r[8],r[2]))||!f.allows(Resource(f.tenant,org,r[0])))continue;
 if(result.items.length==q.limit){result.nextId=result.items[$-1].id;result.nextTime=result.items[$-1].created;return result;}
 StockMovement m;m.id=r[0];m.number=r[1];m.warehouseId=q.warehouse;m.locationId=q.location;m.product=r[2];m.productName=r[3];m.unit=r[4];m.reason=r[5];m.quantity=to!long(r[6]);m.created=cursorTime;m.receiptId=r[9];m.receiptLine=to!long(r[10]);m.deliveryId=r[11];m.deliveryLine=to!long(r[12]);result.items~=m;
 }
 if(rows.length<100)return result;
 }
 }
 StockBalance[] balances(AccessFilter f,AccessFilter w,AccessFilter l,AccessFilter p,string warehouse,string location){stockScope(f,w,l,p,warehouse,location,false);StockBalance[] result;
 foreach(r;db.scopedQuery(f.tenant,"SELECT m.product,p.name,p.unit,SUM(m.quantity),p.organization,COALESCE(r.reserved,0),SUM(m.quantity)-COALESCE(r.reserved,0) FROM inventory_movements m JOIN pim_products p ON p.tenant=m.tenant AND p.id=m.product LEFT JOIN (SELECT product,SUM(quantity) AS reserved FROM inventory_delivery_reservations WHERE tenant=$1 AND warehouse_id=$2 AND location_id=$3 AND state='active' GROUP BY product) r ON r.product=m.product WHERE m.tenant=$1 AND m.warehouse_id=$2 AND m.location_id=$3 GROUP BY m.product,p.name,p.unit,p.organization,r.reserved ORDER BY m.product",[f.tenant,warehouse,location]))if(p.allows(Resource(f.tenant,r[4],r[0])))result~=StockBalance(r[0],r[1],r[2],r[3],r[5],r[6]);return result;}
 StockMovement post(AccessFilter f,AccessFilter w,AccessFilter l,AccessFilter p,StockMovement m,string correlation){if(!validMovement(m.quantity,m.reason)||!correlation.length||!f.actor.length)throw new InvalidInventory;db.transaction({if(m.requestKey.length)db.scopedQuery(f.tenant,"SELECT pg_advisory_xact_lock(hashtextextended(json_build_array($1::text,$2::text,$3::text)::text,0))::text",[f.tenant,f.actor,m.requestKey]);auto org=stockScope(f,w,l,p,m.warehouseId,m.locationId,true);
 auto rows=db.scopedQuery(f.tenant,"SELECT name,unit,organization,status,kind FROM pim_products WHERE tenant=$1 AND id=$2 FOR SHARE",[f.tenant,m.product]);if(rows.length!=1||!p.allows(Resource(f.tenant,rows[0][2],m.product)))throw new InventoryForbidden;if(m.requestKey.length){auto previous=db.scopedQuery(f.tenant,"SELECT id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created FROM inventory_movements WHERE tenant=$1 AND request_actor=$2 AND request_key=$3",[f.tenant,f.actor,m.requestKey]);if(previous.length){auto r=previous[0];if(!f.allows(Resource(f.tenant,org,r[0])))throw new InventoryForbidden;if(r[2]!=m.warehouseId||r[3]!=m.locationId||r[4]!=m.product||to!long(r[7])!=m.quantity||r[8]!=m.reason)throw new InventoryConflict;m.id=r[0];m.number=r[1];m.productName=r[5];m.unit=r[6];m.created=to!long(r[9]);return;}}
 if(rows[0][3]!="active"||rows[0][4]=="service")throw new InventoryConflict;
 auto stock=db.scopedQuery(f.tenant,"SELECT COALESCE(SUM(quantity),0) FROM inventory_movements WHERE tenant=$1 AND warehouse_id=$2 AND location_id=$3 AND product=$4",[f.tenant,m.warehouseId,m.locationId,m.product]);
 auto reserved=db.scopedQuery(f.tenant,"SELECT COALESCE(SUM(quantity),0) FROM inventory_delivery_reservations WHERE tenant=$1 AND warehouse_id=$2 AND location_id=$3 AND product=$4 AND state='active'",[f.tenant,m.warehouseId,m.locationId,m.product]);
 import std.bigint : BigInt;auto next=BigInt(stock[0][0])+BigInt(m.quantity);if(next<BigInt(reserved[0][0])||next>BigInt(long.max))throw new InventoryConflict;
 m.productName=rows[0][0];m.unit=rows[0][1];m.created=Clock.currTime.toUnixTime();m.number="SM-"~to!string(numbers.next(f.tenant,"inventory_movement"));
 if(m.requestKey.length)db.scopedQuery(f.tenant,"INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created,request_actor,request_key) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)",[f.tenant,m.id,m.number,m.warehouseId,m.locationId,m.product,m.productName,m.unit,to!string(m.quantity),m.reason,to!string(m.created),f.actor,m.requestKey]);else db.scopedQuery(f.tenant,"INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)",[f.tenant,m.id,m.number,m.warehouseId,m.locationId,m.product,m.productName,m.unit,to!string(m.quantity),m.reason,to!string(m.created)]);record(f,"inventory.movement.posted",m.id,m.number,correlation);});return m;}
 Warehouse[] warehouses(AccessFilter f){Warehouse[] result;foreach(org;f.organizations)foreach(r;db.scopedQuery(f.tenant,"SELECT id,number,name,organization,status,version FROM inventory_warehouses WHERE tenant=$1 AND organization=$2 ORDER BY number",[f.tenant,org]))if(f.allows(Resource(f.tenant,r[3],r[0])))result~=Warehouse(r[0],r[1],r[2],r[3],r[4],to!long(r[5]));return result;}
 private string parent(AccessFilter f,AccessFilter w,string warehouse,bool lock){if(!f.granted||!w.granted||!f.tenant.length||f.tenant!=w.tenant||f.actor!=w.actor)throw new InventoryForbidden;auto rows=db.scopedQuery(f.tenant,"SELECT organization,status FROM inventory_warehouses WHERE tenant=$1 AND id=$2"~(lock?" FOR SHARE":""),[f.tenant,warehouse]);if(rows.length!=1||!f.allows(Resource(f.tenant,rows[0][0],warehouse))||!w.allows(Resource(f.tenant,rows[0][0],warehouse)))throw new InventoryForbidden;if(lock&&rows[0][1]!="active")throw new InventoryConflict;return rows[0][0];}
 Location[] locations(AccessFilter f,AccessFilter w,string warehouse){auto org=parent(f,w,warehouse,false);Location[] result;foreach(r;db.scopedQuery(f.tenant,"SELECT id,number,warehouse_id,coalesce(parent_id,''),name,kind,status,version FROM inventory_locations WHERE tenant=$1 AND warehouse_id=$2 ORDER BY number",[f.tenant,warehouse]))if(f.allows(Resource(f.tenant,org,r[0])))result~=Location(r[0],r[1],r[2],r[3],r[4],r[5],r[6],to!long(r[7]));return result;}
 private void record(AccessFilter f,string action,string id,string number,string correlation){db.scopedQuery(f.tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[f.tenant,f.actor,action,"business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);events.append(IntegrationEvent(randomUUID().toString(),f.tenant,action~".v1",JSONValue(["id":id,"number":number]).toString()));}
 Warehouse createWarehouse(AccessFilter f,Warehouse w,string correlation){if(!f.allows(Resource(f.tenant,w.organization,w.id))||!f.actor.length||!correlation.length)throw new InventoryForbidden;db.transaction({w.number="WH-"~to!string(numbers.next(f.tenant,"inventory_warehouse"));db.scopedQuery(f.tenant,"INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES($1,$2,$3,$4,$5)",[f.tenant,w.id,w.number,w.name,w.organization]);record(f,"inventory.warehouse.created",w.id,w.number,correlation);});return w;}
 Location createLocation(AccessFilter f,AccessFilter w,Location l,string correlation){if(!f.actor.length||!correlation.length)throw new InventoryForbidden;db.transaction({auto org=parent(f,w,l.warehouseId,true);if(!f.allows(Resource(f.tenant,org,l.id)))throw new InventoryForbidden;if(l.parentId.length){if(!f.allows(Resource(f.tenant,org,l.parentId)))throw new InventoryForbidden;if(db.scopedQuery(f.tenant,"SELECT id FROM inventory_locations WHERE tenant=$1 AND warehouse_id=$2 AND id=$3 AND status='active' FOR SHARE",[f.tenant,l.warehouseId,l.parentId]).length!=1)throw new InventoryConflict;}l.number="LOC-"~to!string(numbers.next(f.tenant,"inventory_location"));db.scopedQuery(f.tenant,"INSERT INTO inventory_locations(tenant,id,number,warehouse_id,parent_id,name,kind) VALUES($1,$2,$3,$4,NULLIF($5,''),$6,$7)",[f.tenant,l.id,l.number,l.warehouseId,l.parentId,l.name,l.kind]);record(f,"inventory.location.created",l.id,l.number,correlation);});return l;}
}
