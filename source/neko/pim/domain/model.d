module neko.pim.domain.model;
import std.algorithm : canFind;
import std.string : strip;
class InvalidProduct : Exception { this(){super("invalid_product");} }
struct Product {
 string id, number, name, organization, kind, unit;
 long revision;
 string status; // empty on input means unchanged

 void validate() const {
  if(!["","active","inactive","archived"].canFind(status) || !name.strip.length || name.length>200 || name.canFind('\0') || organization.length>200 || organization.canFind('\0') || !["goods","service","material","assembly"].canFind(kind) || !["EA","KG","M","L","H"].canFind(unit) || revision<0 || revision==long.max) throw new InvalidProduct;
 }
}
unittest {
 import std.exception : assertThrown;
 auto p=Product("","","Test","sales","goods","EA",0); p.validate();
 p.unit="unknown"; assertThrown!InvalidProduct(p.validate());
}

bool validProductTransition(string from,string target){return from==target || (from=="active" && target=="inactive") || (from=="inactive" && ["active","archived"].canFind(target)) || (from=="archived" && target=="inactive");}
unittest {assert(validProductTransition("active","inactive"));assert(!validProductTransition("active","archived"));assert(!validProductTransition("archived","active"));}
