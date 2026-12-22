module neko.pim.domain.model;
import std.algorithm : canFind;
import std.string : strip;
import uim.foundation.core.datatypes.identifiers.typed : StringId;

alias ProductId = StringId!"Product";
alias MaterialNumber = StringId!"MaterialNumber";
class InvalidProduct : Exception { this(){super("invalid_product");} }
struct Product {
 string id, number, name, organization, kind, unit;
 long revision;
 string status; // empty on input means unchanged

 // Public DTO fields remain the single source of truth for database and HTTP adapters.
 @property ProductId typedId() const { return id.length ? ProductId.fromValue(id) : ProductId.init; }
 @property MaterialNumber typedNumber() const { return number.length ? MaterialNumber.fromValue(number) : MaterialNumber.init; }

 void validate() const {
  if(!["","active","inactive","archived"].canFind(status) || !name.strip.length || name.length>200 || name.canFind('\0') || organization.length>200 || organization.canFind('\0') || !["goods","service","material","assembly"].canFind(kind) || !["EA","KG","M","L","H"].canFind(unit) || revision<0 || revision==long.max) throw new InvalidProduct;
 }
}
unittest {
 import std.exception : assertThrown;
 auto p=Product("","","Test","sales","goods","EA",0); p.validate();
 p.unit="unknown"; assertThrown!InvalidProduct(p.validate());
 assert(!p.typedId.isAssigned && !p.typedNumber.isAssigned);
 p.id = "000123"; p.number = "000123";
 assert(p.typedId == ProductId.fromValue("000123"));
 assert(p.typedNumber == MaterialNumber.fromValue("000123"));
 static assert(!is(ProductId == MaterialNumber));
 p.id = "123"; p.number = "legacy-material";
 assert(p.typedId != ProductId.fromValue("000123"));
 assert(p.typedNumber.value == "legacy-material");
 p.id = ""; p.number = "";
 assert(!p.typedId.isAssigned && !p.typedNumber.isAssigned);
}

bool validProductTransition(string from,string target){return from==target || (from=="active" && target=="inactive") || (from=="inactive" && ["active","archived"].canFind(target)) || (from=="archived" && target=="inactive");}
unittest {assert(validProductTransition("active","inactive"));assert(!validProductTransition("active","archived"));assert(!validProductTransition("archived","active"));}
