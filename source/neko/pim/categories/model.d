module neko.pim.categories.model;
import std.string : strip;
import std.algorithm : canFind;
class InvalidCategory : Exception { this(){super("invalid_category");} }
struct Category {
 string id,parent,de,en;
 void validate() const {
  if(!de.strip.length||!en.strip.length||de.length>120||en.length>120||de.canFind('\0')||en.canFind('\0')||parent.length>64||parent.canFind('\0'))throw new InvalidCategory;
 }
}
