module neko.purchase.rfq.model;
import std.algorithm : canFind;
class InvalidRfq : Exception { this(){super("invalid_rfq");} }
class RfqForbidden : Exception { this(){super("forbidden");} }
class RfqConflict : Exception { this(){super("rfq_conflict");} }
struct InvitedSupplier { string id,name; long revision; }
struct Rfq { string id,number,requisitionId,organization; long created,deadline; InvitedSupplier[] suppliers; }
void validateRfq(string requisition,string[] suppliers,long created,long deadline){
 if(!requisition.length||!suppliers.length||suppliers.length>20||deadline<=created||deadline>253402300799L)throw new InvalidRfq;
 string[] seen;foreach(s;suppliers){if(!s.length||seen.canFind(s))throw new InvalidRfq;seen~=s;}
}
unittest { validateRfq("r",["a","b"],1,2); }
