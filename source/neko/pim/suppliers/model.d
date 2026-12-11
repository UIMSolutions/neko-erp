module neko.pim.suppliers.model;
import std.string : strip;
import std.algorithm : canFind;
class InvalidSupplier : Exception { this(){super("invalid_supplier");} }
struct Supplier {
 string id, product, partner, sku;
 long leadDays, minimum, revision;
 void validate() const {
  if(id.length>64||!product.length||product.length>64||!partner.length||partner.length>64||!sku.strip.length||sku.length>100||leadDays<0||leadDays>3650||minimum<1||minimum>1000000000||revision<0||revision==long.max)throw new InvalidSupplier;
  foreach(s;[id,product,partner,sku])if(s.canFind('\0'))throw new InvalidSupplier;
 }
}
unittest {import std.exception : assertThrown;auto s=Supplier("","p","c","ABC",3,1,0);s.validate();s.minimum=0;assertThrown!InvalidSupplier(s.validate());}
