module neko.sales.deliveries.model;
import std.algorithm : canFind;
class InvalidDelivery : Exception { this(){super("invalid_delivery");} }
class DeliveryForbidden : Exception { this(){super("forbidden");} }
class DeliveryConflict : Exception { this(){super("delivery_conflict");} }
struct DeliveryLine { long lineNo, quantity; }
struct RemainingLine { long lineNo, ordered, remaining; string name, unit; }
struct Delivery { string id, number, orderId, shippingAddress; long created; DeliveryLine[] lines; string status="draft"; long revision=1; string reason; }
void validateDelivery(string orderId, DeliveryLine[] lines){
 if(!orderId.length || orderId.length>64 || orderId.canFind('\0') || !lines.length || lines.length>20)throw new InvalidDelivery;
 long[] seen;foreach(l;lines){if(l.lineNo<1||l.lineNo>20||l.quantity<1||l.quantity>1000000||seen.canFind(l.lineNo))throw new InvalidDelivery;seen~=l.lineNo;}
}
unittest {import std.exception : assertThrown;validateDelivery("o",[DeliveryLine(1,2)]);assertThrown!InvalidDelivery(validateDelivery("o",[DeliveryLine(1,2),DeliveryLine(1,3)]));}

bool validDeliveryTransition(string from,string target){return (from=="draft"&&(target=="released"||target=="cancelled"))||(from=="released"&&(target=="shipped"||target=="cancelled"));}
void validateDeliveryTransition(string orderId,string id,string target,long revision,string reason){
 if(!orderId.length||orderId.length>64||orderId.canFind('\0')||!id.length||id.length>64||id.canFind('\0')||revision<1||revision==long.max||! ["released","shipped","cancelled"].canFind(target)||reason.length>500||reason.canFind('\0')||(target=="cancelled"?reason.length==0:reason.length!=0))throw new InvalidDelivery;
}
unittest {assert(validDeliveryTransition("draft","released"));assert(validDeliveryTransition("released","shipped"));assert(!validDeliveryTransition("shipped","cancelled"));}
