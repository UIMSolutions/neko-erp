module neko.inventory.model;
import std.string : strip;
import std.algorithm : canFind;
class InventoryForbidden : Exception { this(){super("forbidden");} }
class InvalidInventory : Exception { this(){super("invalid_inventory");} }
class InventoryConflict : Exception { this(){super("inventory_conflict");} }
struct Warehouse { string id,number,name,organization; string status="active"; long revision=1; }
struct Location { string id,number,warehouseId,parentId,name,kind; string status="active"; long revision=1; }
bool validName(string s){return s.strip.length>0&&s.length<=200&&!s.canFind('\0');}
bool validKind(string s){return ["zone","storage","bin","inbound","outbound","quarantine"].canFind(s);}
unittest {assert(validName("Lager"));assert(!validName(" "));assert(validKind("bin"));assert(!validKind("other"));}

struct StockMovement { string id,number,warehouseId,locationId,product,productName,unit,reason; long quantity,created; string requestKey,receiptId; long receiptLine; string deliveryId; long deliveryLine; }
struct StockBalance { string product,productName,unit,quantity; string reserved="0",available; }
bool validMovement(long quantity,string reason){return quantity>=-1000000&&quantity<=1000000&&quantity!=0&&reason.strip.length>0&&reason.length<=500&&!reason.canFind('\0');}
unittest {assert(validMovement(-1,"adjustment"));assert(!validMovement(0,"x"));assert(!validMovement(1," "));}

struct LedgerQuery { string warehouse,location,product; long fromTime=0,toTime=long.max; long cursorTime=0; string cursorId; long limit=50; }
struct LedgerPage { StockMovement[] items; string nextId; long nextTime; }
bool validLedgerQuery(LedgerQuery q){
 foreach(s;[q.warehouse,q.location,q.product,q.cursorId])if(s.length>64||s.canFind('\0'))return false;
 return q.warehouse.length>0&&q.location.length>0&&q.fromTime>=0&&q.toTime>q.fromTime&&q.limit>=1&&q.limit<=100&&q.cursorTime>=0&&(q.cursorId.length?(q.cursorTime>=q.fromTime&&q.cursorTime<q.toTime):q.cursorTime==0);
}
unittest { LedgerQuery q; q.warehouse="w";q.location="l";assert(validLedgerQuery(q));q.limit=101;assert(!validLedgerQuery(q)); }

/** Reservation request identifies a delivery line and a concrete stock location.
 * Product and quantity must be derived from the persisted sales line by the adapter.
 */
struct ReservationTarget { long lineNo; string warehouseId,locationId; }
enum ReservationState { active, released, consumed }
struct StockReservation {
 string deliveryId;
 long lineNo;
 string warehouseId,locationId,product;
 long quantity;
 ReservationState state=ReservationState.active;
}
bool validReservationTargets(string deliveryId, ReservationTarget[] targets){
 if(!deliveryId.length||deliveryId.length>64||deliveryId.canFind('\0')||!targets.length||targets.length>20)return false;
 long[] seen;
 foreach(t;targets){
  if(t.lineNo<1||t.lineNo>20||seen.canFind(t.lineNo))return false;
  foreach(id;[t.warehouseId,t.locationId])if(!id.length||id.length>64||id.canFind('\0')||id.strip!=id)return false;
  seen~=t.lineNo;
 }
 return true;
}
unittest {
 auto a=ReservationTarget(1,"w","l");
 auto b=ReservationTarget(2,"w","l");
 assert(validReservationTargets("d",[a,b]));
 assert(!validReservationTargets("d",[a,a]));
 assert(!validReservationTargets("",[a]));
 assert(!validReservationTargets("d",[ReservationTarget(0,"w","l")]));
 assert(!validReservationTargets("d",[ReservationTarget(1,"w","")]));
 assert(!validReservationTargets("d",[ReservationTarget(1," w","l")]));
 assert(!validReservationTargets("d",[]));
}
