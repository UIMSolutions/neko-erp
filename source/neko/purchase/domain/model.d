module neko.purchase.domain.model;
import std.algorithm : canFind;
class InvalidPurchase : Exception { this(){super("invalid_purchase");} }
class PurchaseForbidden : Exception { this(){super("forbidden");} }
class PurchaseConflict : Exception { this(){super("purchase_source_changed");} }
struct PurchaseRequestLine { string product; long quantity; }
struct PurchaseLine {
 string product, number, name, unit, priceId, relationId, supplierSku;
 long quantity, amountMinor, leadDays, minimum, productVersion, priceVersion, relationVersion;
 long total() const {
  if(quantity<1||quantity>1000000||amountMinor<0||amountMinor>1000000000000L||minimum<1||quantity<minimum||leadDays<0||leadDays>3650)throw new InvalidPurchase;
  return quantity*amountMinor;
 }
}
struct PurchaseOrder {
 string requisitionId, supplierQuoteId, awardReason;
 string id, number, organization, supplier, supplierName, currency;
 long supplierVersion, created;
 string status="draft", cancellationReason; long revision=1;
 PurchaseLine[] lines;
 long total() const {
  if(!lines.length||lines.length>20||!["EUR","USD","GBP","CHF"].canFind(currency))throw new InvalidPurchase;
  long sum; string[] seen;
  foreach(l;lines){if(!l.product.length||seen.canFind(l.product))throw new InvalidPurchase;seen~=l.product;auto n=l.total();if(n>long.max-sum)throw new InvalidPurchase;sum+=n;}
  return sum;
 }
}
unittest {
 import std.exception : assertThrown;
 PurchaseLine l;l.product="p";l.quantity=100;l.minimum=100;l.amountMinor=199;assert(l.total()==19900);
 l.quantity=99;assertThrown!InvalidPurchase(l.total());
 PurchaseOrder o;o.currency="EUR";l.quantity=100;o.lines=[l,l];assertThrown!InvalidPurchase(o.total());
 o.lines=[];foreach(i;0..10){import std.conv : to;l.product=to!string(i);l.quantity=1000000;l.amountMinor=1000000000000L;o.lines~=l;}assertThrown!InvalidPurchase(o.total());
}

void validatePurchaseTransition(string target,string reason,long revision){
 import std.string : strip;
 if(revision<1||revision==long.max||!["released","cancelled"].canFind(target)||reason.length>500||reason.canFind('\0')||(target=="cancelled"?!reason.strip.length:reason.length!=0))throw new InvalidPurchase;
}
unittest {
 import std.exception : assertThrown;
 validatePurchaseTransition("released","",1);
 validatePurchaseTransition("cancelled","duplicate",1);
 assertThrown!InvalidPurchase(validatePurchaseTransition("cancelled"," ",1));
 assertThrown!InvalidPurchase(validatePurchaseTransition("released","reason",1));
 assertThrown!InvalidPurchase(validatePurchaseTransition("draft","",1));
}
