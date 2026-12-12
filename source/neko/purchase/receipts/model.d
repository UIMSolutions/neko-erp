module neko.purchase.receipts.model;
import std.algorithm : canFind;
class InvalidGoodsReceipt : Exception { this(){super("invalid_receipt");} }
class GoodsReceiptForbidden : Exception { this(){super("forbidden");} }
class GoodsReceiptConflict : Exception { this(){super("receipt_conflict");} }
struct GoodsReceiptLine { long lineNo, quantity; }
struct RemainingLine { long lineNo, ordered, remaining; string name, unit; long received; }
struct GoodsReceipt { string id, number, orderId; long created; GoodsReceiptLine[] lines; string status="draft"; long revision=1; string reason; string inventoryStatus="not_linked"; }
void validateGoodsReceipt(string orderId, GoodsReceiptLine[] lines){
 if(!orderId.length || orderId.length>64 || orderId.canFind('\0') || !lines.length || lines.length>20)throw new InvalidGoodsReceipt;
 long[] seen;foreach(l;lines){if(l.lineNo<1||l.lineNo>20||l.quantity<1||l.quantity>1000000||seen.canFind(l.lineNo))throw new InvalidGoodsReceipt;seen~=l.lineNo;}
}
unittest {import std.exception : assertThrown;validateGoodsReceipt("o",[GoodsReceiptLine(1,2)]);assertThrown!InvalidGoodsReceipt(validateGoodsReceipt("o",[GoodsReceiptLine(1,2),GoodsReceiptLine(1,3)]));}

bool validGoodsReceiptTransition(string from,string target){return from=="draft"&&(target=="posted"||target=="cancelled");}
void validateGoodsReceiptTransition(string orderId,string id,string target,long revision,string reason){
 if(!orderId.length||orderId.length>64||orderId.canFind('\0')||!id.length||id.length>64||id.canFind('\0')||revision<1||revision==long.max||! ["posted","cancelled"].canFind(target)||reason.length>500||reason.canFind('\0')||(target=="cancelled"?reason.length==0:reason.length!=0))throw new InvalidGoodsReceipt;
}
unittest {assert(validGoodsReceiptTransition("draft","posted"));assert(!validGoodsReceiptTransition("posted","cancelled"));}
