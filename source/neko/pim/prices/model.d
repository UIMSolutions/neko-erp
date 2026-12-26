module neko.pim.prices.model;
import neko.money.domain.model : isSupportedCurrency;
import std.algorithm : canFind;
class InvalidPrice : Exception { this(){super("invalid_price");} }
struct Price {
 string id, product, kind, currency;
 long amountMinor, minimum, starts, ends, revision;
 void validate() const {
  if(id.length>64||!product.length||product.length>64||!["sales","purchase"].canFind(kind)||!isSupportedCurrency(currency)||amountMinor<0||amountMinor>1000000000000L||minimum<1||minimum>1000000000||starts<0||starts>253402300799L||ends<0||ends>253402300799L||(ends!=0&&ends<=starts)||revision<0||revision==long.max)throw new InvalidPrice;
  foreach(s;[id,product])if(s.canFind('\0'))throw new InvalidPrice;
 }
}
// Caller supplies only authorized prices for one product. Highest applicable tier,
// then newest start, then stable ID. End is exclusive; zero means unlimited.
Price resolve(Price[] rows,string kind,string currency,long quantity,long now){
 Price best;
 foreach(p;rows) if(p.kind==kind&&p.currency==currency&&p.minimum<=quantity&&p.starts<=now&&(p.ends==0||now<p.ends)){
  if(!best.id.length||p.minimum>best.minimum||(p.minimum==best.minimum&&(p.starts>best.starts||(p.starts==best.starts&&p.id<best.id))))best=p;
 }
 return best;
}
unittest {
 import std.exception : assertThrown;
 auto p=Price("a","p","sales","EUR",1234,1,0,0,1);p.validate();
 auto q=p;q.id="b";q.minimum=10;q.amountMinor=999;q.ends=100;
 assert(resolve([p,q],"sales","EUR",10,99).id=="b");
 assert(resolve([p,q],"sales","EUR",10,100).id=="a");
 q.amountMinor=-1;assertThrown!InvalidPrice(q.validate());
}
