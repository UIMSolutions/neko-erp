module neko.purchase.domain.model;
import std.algorithm : canFind;
import uim.foundation.core.datatypes.identifiers.typed : StringId;
import neko.pim.domain.model : ProductId, MaterialNumber;
import neko.crm.domain.customer : CustomerId;
// Sales orders and quotations share a DTO; purchase orders have a separate identity.
alias PurchaseOrderId = StringId!"PurchaseOrder";
alias PurchaseOrderNumber = StringId!"PurchaseOrderNumber";
class InvalidPurchase : Exception { this(){super("invalid_purchase");} }
class PurchaseForbidden : Exception { this(){super("forbidden");} }
class PurchaseConflict : Exception { this(){super("purchase_source_changed");} }
struct PurchaseRequestLine {
 string product; long quantity;
 @property ProductId typedProductId() const { return product.length ? ProductId.fromValue(product) : ProductId.init; }
}
struct PurchaseLine {
 string product, number, name, unit, priceId, relationId, supplierSku;
 long quantity, amountMinor, leadDays, minimum, productVersion, priceVersion, relationVersion;
 @property ProductId typedProductId() const { return product.length ? ProductId.fromValue(product) : ProductId.init; }
 @property MaterialNumber typedMaterialNumber() const { return number.length ? MaterialNumber.fromValue(number) : MaterialNumber.init; }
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
 // Computed views preserve the public DTO and persistence representation.
 @property PurchaseOrderId typedId() const { return id.length ? PurchaseOrderId.fromValue(id) : PurchaseOrderId.init; }
 @property PurchaseOrderNumber typedNumber() const { return number.length ? PurchaseOrderNumber.fromValue(number) : PurchaseOrderNumber.init; }
 @property CustomerId typedSupplierId() const { return supplier.length ? CustomerId.fromValue(supplier) : CustomerId.init; }
 long total() const {
  if(!lines.length||lines.length>20||!["EUR","USD","GBP","CHF"].canFind(currency))throw new InvalidPurchase;
  long sum; ProductId[] seen;
  foreach(l;lines){auto productId=l.typedProductId;if(!productId.isAssigned||seen.canFind(productId))throw new InvalidPurchase;seen~=productId;auto n=l.total();if(n>long.max-sum)throw new InvalidPurchase;sum+=n;}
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

unittest {
 PurchaseOrder d;
 assert(!d.typedId.isAssigned && !d.typedNumber.isAssigned && !d.typedSupplierId.isAssigned);
 d.id="000123"; d.number="000123"; d.supplier="partner-001";
 assert(d.typedId.value=="000123" && d.typedNumber.value=="000123");
 assert(d.typedSupplierId==CustomerId.fromValue("partner-001"));
 static assert(!is(PurchaseOrderId == PurchaseOrderNumber));
 static assert(!is(PurchaseOrderId == ProductId));
 d.id="123"; assert(d.typedId!=PurchaseOrderId.fromValue("000123"));
 PurchaseRequestLine r; assert(!r.typedProductId.isAssigned); r.product="000123";
 PurchaseLine l; l.product="000123"; l.number="000009";
 assert(r.typedProductId==l.typedProductId && l.typedMaterialNumber.value=="000009");
 d.currency="EUR"; l.quantity=1; l.minimum=1; l.amountMinor=1; auto other=l; other.product="123";
 d.lines=[l,other]; assert(d.total()==2);
 import std.exception : assertThrown;
 d.lines=[l,l]; assertThrown!InvalidPurchase(d.total());
}
