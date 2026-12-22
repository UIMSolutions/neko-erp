module neko.inventory.model;
import std.string : strip;
import std.algorithm : canFind;
import uim.foundation.core.datatypes.identifiers.typed : StringId, LongId, TypedIdentifier;
import neko.pim.domain.model : ProductId;
import neko.sales.deliveries.model : DeliveryId, DeliveryLineNumber;
import neko.purchase.receipts.model : ReceiptId, ReceiptLineNumber;

alias WarehouseId = StringId!"Warehouse";
alias LocationId = StringId!"Location";
alias StockMovementId = StringId!"StockMovement";

// Match the existing tenant-scoped SQL keys; no concatenated surrogate.
struct ReservationKey { enum isIdentifierKey = true; string tenant, deliveryId; long lineNo; }
struct ReceiptMovementKey { enum isIdentifierKey = true; string tenant, receiptId; long lineNo; }
alias ReservationId = TypedIdentifier!("InventoryReservation", ReservationKey);
alias ReceiptMovementId = TypedIdentifier!("InventoryReceiptMovement", ReceiptMovementKey);

ReservationId reservationIdentity(string tenant, string deliveryId, long lineNo) {
 if(!tenant.length || !deliveryId.length || deliveryId.length>64 || deliveryId.canFind('\0') || lineNo<1 || lineNo>20) return ReservationId.init;
 return ReservationId.fromValue(ReservationKey(tenant,deliveryId,lineNo));
}
ReceiptMovementId receiptMovementIdentity(string tenant, string receiptId, long lineNo) {
 if(!tenant.length || !receiptId.length || receiptId.length>64 || receiptId.canFind('\0') || lineNo<1 || lineNo>20) return ReceiptMovementId.init;
 return ReceiptMovementId.fromValue(ReceiptMovementKey(tenant,receiptId,lineNo));
}
class InventoryForbidden : Exception { this(){super("forbidden");} }
class InvalidInventory : Exception { this(){super("invalid_inventory");} }
class InventoryConflict : Exception { this(){super("inventory_conflict");} }
struct Warehouse { string id,number,name,organization; string status="active"; long revision=1;
 @property WarehouseId typedId() const { return id.length ? WarehouseId.fromValue(id) : WarehouseId.init; }
}
struct Location { string id,number,warehouseId,parentId,name,kind; string status="active"; long revision=1;
 @property LocationId typedId() const { return id.length ? LocationId.fromValue(id) : LocationId.init; }
 @property WarehouseId typedWarehouseId() const { return warehouseId.length ? WarehouseId.fromValue(warehouseId) : WarehouseId.init; }
 @property LocationId typedParentId() const { return parentId.length ? LocationId.fromValue(parentId) : LocationId.init; }
}
bool validName(string s){return s.strip.length>0&&s.length<=200&&!s.canFind('\0');}
bool validKind(string s){return ["zone","storage","bin","inbound","outbound","quarantine"].canFind(s);}
unittest {assert(validName("Lager"));assert(!validName(" "));assert(validKind("bin"));assert(!validKind("other"));}

struct StockMovement { string id,number,warehouseId,locationId,product,productName,unit,reason; long quantity,created; string requestKey,receiptId; long receiptLine; string deliveryId; long deliveryLine;
 @property StockMovementId typedId() const { return id.length ? StockMovementId.fromValue(id) : StockMovementId.init; }
 @property WarehouseId typedWarehouseId() const { return warehouseId.length ? WarehouseId.fromValue(warehouseId) : WarehouseId.init; }
 @property LocationId typedLocationId() const { return locationId.length ? LocationId.fromValue(locationId) : LocationId.init; }
 @property ProductId typedProductId() const { return product.length ? ProductId.fromValue(product) : ProductId.init; }
 @property ReceiptId typedReceiptId() const { return receiptId.length ? ReceiptId.fromValue(receiptId) : ReceiptId.init; }
 @property DeliveryId typedDeliveryId() const { return deliveryId.length ? DeliveryId.fromValue(deliveryId) : DeliveryId.init; }
 @property ReceiptLineNumber typedReceiptLine() const { return receiptLine>=1 && receiptLine<=20 ? ReceiptLineNumber.fromValue(receiptLine) : ReceiptLineNumber.init; }
 @property DeliveryLineNumber typedDeliveryLine() const { return deliveryLine>=1 && deliveryLine<=20 ? DeliveryLineNumber.fromValue(deliveryLine) : DeliveryLineNumber.init; }
 ReceiptMovementId typedReceiptKey(string tenant) const { return receiptMovementIdentity(tenant,receiptId,receiptLine); }
 ReservationId typedReservationKey(string tenant) const { return reservationIdentity(tenant,deliveryId,deliveryLine); }
}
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
struct ReservationTarget { long lineNo; string warehouseId,locationId;
 @property DeliveryLineNumber typedLineNo() const { return lineNo>=1 && lineNo<=20 ? DeliveryLineNumber.fromValue(lineNo) : DeliveryLineNumber.init; }
 ReservationId typedKey(string tenant,string deliveryId) const { return reservationIdentity(tenant,deliveryId,lineNo); }
}
enum ReservationState { active, released, consumed }
struct StockReservation {
 string deliveryId;
 long lineNo;
 string warehouseId,locationId,product;
 long quantity;
 ReservationState state=ReservationState.active;
 ReservationId typedKey(string tenant) const { return reservationIdentity(tenant,deliveryId,lineNo); }
}
bool validReservationTargets(string deliveryId, ReservationTarget[] targets){
 if(!deliveryId.length||deliveryId.length>64||deliveryId.canFind('\0')||!targets.length||targets.length>20)return false;
 DeliveryLineNumber[] seen;
 foreach(t;targets){
  auto line=t.typedLineNo;
  if(!line.isAssigned||seen.canFind(line))return false;
  foreach(id;[t.warehouseId,t.locationId])if(!id.length||id.length>64||id.canFind('\0')||id.strip!=id)return false;
  seen~=line;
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

unittest {
 static assert(!is(WarehouseId == LocationId));
 static assert(!is(DeliveryLineNumber == ReceiptLineNumber));
 static assert(!is(ReservationId == ReceiptMovementId));
 assert(LongId!"GenericRow".fromValue(0).isAssigned);
 assert(!ReservationTarget(0,"w","l").typedLineNo.isAssigned);
 Warehouse w; w.id="000123"; assert(w.typedId.value=="000123");
 Location l; l.id="000123"; l.warehouseId=w.id;
 assert(l.typedWarehouseId==w.typedId && !l.typedParentId.isAssigned);
 auto t=ReservationTarget(1,"w","l");
 auto key=t.typedKey("tenant-a","000123");
 assert(key.isAssigned && key.value.lineNo==1);
 assert(key!=t.typedKey("tenant-b","000123"));
 assert(key!=t.typedKey("tenant-a","123"));
 assert(key!=ReservationTarget(2,"w","l").typedKey("tenant-a","000123"));
 assert(!t.typedKey("","000123").isAssigned && !t.typedKey("tenant-a","").isAssigned);
 assert(!ReservationTarget(21,"w","l").typedKey("tenant-a","000123").isAssigned);
 StockReservation reservation; reservation.deliveryId="000123"; reservation.lineNo=1;
 assert(reservation.typedKey("tenant-a")==key);
 StockMovement m; assert(!m.typedReceiptKey("tenant-a").isAssigned && !m.typedReservationKey("tenant-a").isAssigned);
 m.deliveryId="000123"; m.deliveryLine=1; assert(m.typedReservationKey("tenant-a")==key);
 m.deliveryId=""; m.deliveryLine=0; m.receiptId="000123"; m.receiptLine=1;
 assert(m.typedReceiptKey("tenant-a").isAssigned && m.typedReceiptKey("tenant-a")!=m.typedReceiptKey("tenant-b"));
}
