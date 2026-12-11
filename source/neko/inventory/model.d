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

struct StockMovement { string id,number,warehouseId,locationId,product,productName,unit,reason; long quantity,created; string requestKey; }
struct StockBalance { string product,productName,unit,quantity; }
bool validMovement(long quantity,string reason){return quantity>=-1000000&&quantity<=1000000&&quantity!=0&&reason.strip.length>0&&reason.length<=500&&!reason.canFind('\0');}
unittest {assert(validMovement(-1,"adjustment"));assert(!validMovement(0,"x"));assert(!validMovement(1," "));}

struct LedgerQuery { string warehouse,location,product; long fromTime=0,toTime=long.max; long cursorTime=0; string cursorId; long limit=50; }
struct LedgerPage { StockMovement[] items; string nextId; long nextTime; }
bool validLedgerQuery(LedgerQuery q){
 foreach(s;[q.warehouse,q.location,q.product,q.cursorId])if(s.length>64||s.canFind('\0'))return false;
 return q.warehouse.length>0&&q.location.length>0&&q.fromTime>=0&&q.toTime>q.fromTime&&q.limit>=1&&q.limit<=100&&q.cursorTime>=0&&(q.cursorId.length?(q.cursorTime>=q.fromTime&&q.cursorTime<q.toTime):q.cursorTime==0);
}
unittest { LedgerQuery q; q.warehouse="w";q.location="l";assert(validLedgerQuery(q));q.limit=101;assert(!validLedgerQuery(q)); }

// Required identifiers must be validated before libpq parameter binding.
bool validInventoryId(string id){return id.length>0&&id.length<=64&&!id.canFind('\0');}
unittest {assert(validInventoryId("loc-1"));assert(!validInventoryId(""));assert(!validInventoryId("a\0b"));assert(!validInventoryId("123456789012345678901234567890123456789012345678901234567890123456789"));}
