module neko.sales.deliveries.model;
import std.algorithm : canFind;
import uim.foundation.core.datatypes.identifiers.typed : StringId, LongId;

alias DeliveryId = StringId!"Delivery";
alias DeliveryLineNumber = LongId!"DeliveryLineNumber";
/// Positions are 1–20 in this document domain; Foundation numeric IDs can represent zero.
DeliveryLineNumber deliveryLineNumber(long lineNo) { return lineNo>=1 && lineNo<=20 ? DeliveryLineNumber.fromValue(lineNo) : DeliveryLineNumber.init; }
class InvalidDelivery : Exception { this(){super("invalid_delivery");} }
class DeliveryForbidden : Exception { this(){super("forbidden");} }
class DeliveryConflict : Exception { this(){super("delivery_conflict");} }
struct DeliveryLine {
 long lineNo, quantity;
 @property DeliveryLineNumber typedLineNo() const { return deliveryLineNumber(lineNo); }
}
struct RemainingLine { long lineNo, ordered, remaining; string name, unit;
 @property DeliveryLineNumber typedLineNo() const { return deliveryLineNumber(lineNo); }
}
struct Delivery { string id, number, orderId, shippingAddress; long created; DeliveryLine[] lines; string status="draft"; long revision=1; string reason;
 @property DeliveryId typedId() const { return id.length ? DeliveryId.fromValue(id) : DeliveryId.init; }
}
void validateDelivery(string orderId, DeliveryLine[] lines){
 if(!orderId.length || orderId.length>64 || orderId.canFind('\0') || !lines.length || lines.length>20)throw new InvalidDelivery;
 DeliveryLineNumber[] seen;foreach(l;lines){auto line=l.typedLineNo;if(!line.isAssigned||l.quantity<1||l.quantity>1000000||seen.canFind(line))throw new InvalidDelivery;seen~=line;}
}
unittest {import std.exception : assertThrown;validateDelivery("o",[DeliveryLine(1,2)]);assertThrown!InvalidDelivery(validateDelivery("o",[DeliveryLine(1,2),DeliveryLine(1,3)]));}

bool validDeliveryTransition(string from,string target){return (from=="draft"&&(target=="released"||target=="cancelled"))||(from=="released"&&(target=="shipped"||target=="cancelled"));}
void validateDeliveryTransition(string orderId,string id,string target,long revision,string reason){
 if(!orderId.length||orderId.length>64||orderId.canFind('\0')||!id.length||id.length>64||id.canFind('\0')||revision<1||revision==long.max||! ["released","shipped","cancelled"].canFind(target)||reason.length>500||reason.canFind('\0')||(target=="cancelled"?reason.length==0:reason.length!=0))throw new InvalidDelivery;
}
unittest {assert(validDeliveryTransition("draft","released"));assert(validDeliveryTransition("released","shipped"));assert(!validDeliveryTransition("shipped","cancelled"));}

unittest {
 assert(!DeliveryLine(0,1).typedLineNo.isAssigned);
 assert(!DeliveryLine(21,1).typedLineNo.isAssigned);
 assert(DeliveryLine(20,1).typedLineNo.value==20);
 RemainingLine remaining; remaining.lineNo=20;
 assert(remaining.typedLineNo == DeliveryLine(20,1).typedLineNo);
 remaining.lineNo=0; assert(!remaining.typedLineNo.isAssigned);
 remaining.lineNo=21; assert(!remaining.typedLineNo.isAssigned);
}
