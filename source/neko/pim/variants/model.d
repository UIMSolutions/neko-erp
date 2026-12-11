module neko.pim.variants.model;
import std.string : strip;
import std.algorithm : canFind;
class InvalidVariant : Exception { this(){super("invalid_variant");} }
struct Variant {
 string id, product, sku, name, color, size;
 long revision;
 void validate() const {
  if(id.length>64||product.length==0||product.length>64||sku.length==0||sku.length>64||!name.strip.length||name.length>200||color.length>100||size.length>100||revision<0||revision==long.max)throw new InvalidVariant;
  foreach(c;sku)if(!((c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='-'||c=='_'))throw new InvalidVariant;
  foreach(s;[id,product,name,color,size])if(s.canFind('\0'))throw new InvalidVariant;
 }
}
unittest {
 import std.exception : assertThrown;
 auto v=Variant("","p","SKU-1","Red","red","M",0);v.validate();v.sku="bad sku";assertThrown!InvalidVariant(v.validate());
}
