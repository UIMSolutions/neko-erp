module neko.purchase.receipts.model;
import std.algorithm : canFind;
import uim.foundation.core.datatypes.identifiers.typed : StringId, LongId;

alias ReceiptId = StringId!"Receipt";
alias ReceiptLineNumber = LongId!"ReceiptLineNumber";
/// Positions are 1–20 in this document domain; Foundation numeric IDs can represent zero.
ReceiptLineNumber receiptLineNumber(long lineNo) { return lineNo>=1 && lineNo<=20 ? ReceiptLineNumber.fromValue(lineNo) : ReceiptLineNumber.init; }
class InvalidGoodsReceipt : Exception { this(){super("invalid_receipt");} }
class GoodsReceiptForbidden : Exception { this(){super("forbidden");} }
class GoodsReceiptConflict : Exception { this(){super("receipt_conflict");} }
struct GoodsReceiptLine {
 long lineNo, quantity;
 @property ReceiptLineNumber typedLineNo() const { return receiptLineNumber(lineNo); }
}
struct RemainingLine { long lineNo, ordered, remaining; string name, unit; long received;
 @property ReceiptLineNumber typedLineNo() const { return receiptLineNumber(lineNo); }
}
struct GoodsReceipt { string id, number, orderId; long created; GoodsReceiptLine[] lines; string status="draft"; long revision=1; string reason; string inventoryStatus="not_linked";
 @property ReceiptId typedId() const { return id.length ? ReceiptId.fromValue(id) : ReceiptId.init; }
}
void validateGoodsReceipt(string orderId, GoodsReceiptLine[] lines){
 if(!orderId.length || orderId.length>64 || orderId.canFind('\0') || !lines.length || lines.length>20)throw new InvalidGoodsReceipt;
 ReceiptLineNumber[] seen;foreach(l;lines){auto line=l.typedLineNo;if(!line.isAssigned||l.quantity<1||l.quantity>1000000||seen.canFind(line))throw new InvalidGoodsReceipt;seen~=line;}
}
unittest {import std.exception : assertThrown;validateGoodsReceipt("o",[GoodsReceiptLine(1,2)]);assertThrown!InvalidGoodsReceipt(validateGoodsReceipt("o",[GoodsReceiptLine(1,2),GoodsReceiptLine(1,3)]));}

bool validGoodsReceiptTransition(string from,string target){return from=="draft"&&(target=="posted"||target=="cancelled");}
void validateGoodsReceiptTransition(string orderId,string id,string target,long revision,string reason){
 if(!orderId.length||orderId.length>64||orderId.canFind('\0')||!id.length||id.length>64||id.canFind('\0')||revision<1||revision==long.max||! ["posted","cancelled"].canFind(target)||reason.length>500||reason.canFind('\0')||(target=="cancelled"?reason.length==0:reason.length!=0))throw new InvalidGoodsReceipt;
}
unittest {assert(validGoodsReceiptTransition("draft","posted"));assert(!validGoodsReceiptTransition("posted","cancelled"));}

unittest {
 assert(!GoodsReceiptLine(0,1).typedLineNo.isAssigned);
 assert(!GoodsReceiptLine(21,1).typedLineNo.isAssigned);
 assert(GoodsReceiptLine(20,1).typedLineNo.value==20);
 RemainingLine remaining; remaining.lineNo=20;
 assert(remaining.typedLineNo == GoodsReceiptLine(20,1).typedLineNo);
 remaining.lineNo=0; assert(!remaining.typedLineNo.isAssigned);
 remaining.lineNo=21; assert(!remaining.typedLineNo.isAssigned);
}
