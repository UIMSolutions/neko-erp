module neko.purchase.requisitions.model;
import std.algorithm : canFind;
import std.string : strip;
class InvalidRequisition : Exception { this(){super("invalid_requisition");} }
class RequisitionForbidden : Exception { this(){super("forbidden");} }
class RequisitionConflict : Exception { this(){super("requisition_conflict");} }
struct Demand { string product; long quantity, requiredAt; }
struct RequisitionLine { string product, number, name, unit; long quantity, requiredAt, productVersion; }
struct Requisition { string id, number, organization, requester, purpose, reason; long created; string status="draft"; long revision=1; RequisitionLine[] lines; }
void validateTransition(string target,string reason,long revision){
 if(revision<1||revision==long.max||!["submitted","approved","rejected","cancelled"].canFind(target)||reason.length>500||reason.canFind('\0')||((target=="rejected"||target=="cancelled")?!reason.strip.length:reason.length!=0))throw new InvalidRequisition;
}
bool allowedTransition(string from,string target){return (from=="draft"&&(target=="submitted"||target=="cancelled"))||(from=="submitted"&&(target=="approved"||target=="rejected"));}
unittest { assert(allowedTransition("draft","submitted")); assert(!allowedTransition("draft","approved")); assert(!allowedTransition("approved","cancelled")); }
