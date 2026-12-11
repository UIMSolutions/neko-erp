module neko.money.taxes.model;
class InvalidTax : Exception { this(){super("invalid_tax");} }
struct TaxRate {
 string code; long starts,bps;
 void validate() const {
  if(!code.length||code.length>32||starts<0||starts>253402300799L||bps<0||bps>10000)throw new InvalidTax;
  foreach(c;code)if(!((c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'))throw new InvalidTax;
 }
}
// Latest effective start wins. Missing configuration is never treated as zero tax.
TaxRate resolveTax(TaxRate[] rows,string code,long at){
 TaxRate result;bool found=false;
 foreach(r;rows)if(r.code==code&&r.starts<=at&&(!found||r.starts>result.starts)){result=r;found=true;}
 if(!found)throw new InvalidTax;return result;
}
unittest {
 import std.exception : assertThrown;
 auto rows=[TaxRate("TEST",0,700),TaxRate("TEST",100,1900)];
 assert(resolveTax(rows,"TEST",99).bps==700);assert(resolveTax(rows,"TEST",100).bps==1900);
 assertThrown!InvalidTax(resolveTax(rows,"MISSING",100));
}
