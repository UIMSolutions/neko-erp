module neko.sales.domain.model;
import std.algorithm : canFind;
import uim.foundation.core.datatypes.identifiers.typed : StringId;
import neko.pim.domain.model : ProductId, MaterialNumber;
import neko.crm.domain.customer : CustomerId;
import neko.money.domain.model;
// Sales orders and quotations share a DTO; purchase orders have a separate identity.
alias SalesDocumentId = StringId!"SalesDocument";
alias SalesDocumentNumber = StringId!"SalesDocumentNumber";
class InvalidOrder : Exception { this(){super("invalid_order");} }
class OrderForbidden : Exception { this(){super("forbidden");} }
class OrderConflict : Exception { this(){super("order_source_changed");} }
struct OrderRequestLine {
 string product; long quantity;
 @property ProductId typedProductId() const { return product.length ? ProductId.fromValue(product) : ProductId.init; }
}
struct OrderLine {
 string product, number, name, unit, priceId;
 long quantity, amountMinor, productVersion, priceVersion;
 string taxCode; long taxStarts,taxBps,discountBps;
 @property ProductId typedProductId() const { return product.length ? ProductId.fromValue(product) : ProductId.init; }
 @property MaterialNumber typedMaterialNumber() const { return number.length ? MaterialNumber.fromValue(number) : MaterialNumber.init; }
 Calculation calculation() const { return calculateLine(amountMinor,quantity,discountBps,taxBps); }
 long total() const { if(quantity<1||quantity>1000000||amountMinor<0||amountMinor>1000000000000L)throw new InvalidOrder;return quantity*amountMinor; }
}
struct SalesOrder {
 string id, number, organization, customer, customerName, currency;
 long customerVersion, created;
 long validUntil; // quotations only
 string status="draft", cancellationReason;
 long revision=1;
 DocumentAddresses addresses;
 OrderLine[] lines;
 // Computed views preserve the public DTO and persistence representation.
 @property SalesDocumentId typedId() const { return id.length ? SalesDocumentId.fromValue(id) : SalesDocumentId.init; }
 @property SalesDocumentNumber typedNumber() const { return number.length ? SalesDocumentNumber.fromValue(number) : SalesDocumentNumber.init; }
 @property CustomerId typedCustomerId() const { return customer.length ? CustomerId.fromValue(customer) : CustomerId.init; }
 bool calculated() const { return lines.length>0 && lines[0].taxCode.length>0; }
 Calculation calculation() const { CalculationInput[] inputs; foreach(l;lines)inputs~=CalculationInput(l.amountMinor,l.quantity,l.discountBps,l.taxBps); return calculateDocument(inputs); }
 long total() const { if(!lines.length||lines.length>20)throw new InvalidOrder;long sum;foreach(ref l;lines){auto amount=l.total();if(amount>long.max-sum)throw new InvalidOrder;sum+=amount;}return sum; }
}
unittest {
 import std.exception : assertThrown;
 OrderLine l; l.quantity=3;l.amountMinor=199;assert(l.total()==597);
 l.quantity=0;assertThrown!InvalidOrder(l.total());
 SalesOrder o;l.quantity=1000000;l.amountMinor=1000000000000L;foreach(i;0..10)o.lines~=l;assertThrown!InvalidOrder(o.total());
}

bool validOrderTransition(string from,string target){return from=="draft" && (target=="released" || target=="cancelled");}
void validateOrderTransition(string target,string reason,long revision){
 if(revision<1 || revision==long.max || !(target=="released"||target=="cancelled") || reason.length>500 || reason.canFind('\0') || (target=="cancelled" ? !reason.length : reason.length!=0))throw new InvalidOrder;
}
unittest {assert(validOrderTransition("draft","released"));assert(validOrderTransition("draft","cancelled"));assert(!validOrderTransition("released","cancelled"));}

// Explicitly entered document text, not an authoritative CRM address lookup.
struct DocumentAddresses {
 string issuer, billingAddress, shippingAddress;
 void validate() const {
  foreach(v;[issuer,billingAddress,shippingAddress])
   if(v.length>1000 || v.canFind('\0'))throw new InvalidOrder;
 }
}
unittest {
 import std.exception : assertThrown;
 DocumentAddresses("Issuer", "Billing", "Shipping").validate();
 assertThrown!InvalidOrder(DocumentAddresses("a\0b", "", "").validate());
}

unittest {
 SalesOrder d;
 assert(!d.typedId.isAssigned && !d.typedNumber.isAssigned && !d.typedCustomerId.isAssigned);
 d.id="000123"; d.number="000123"; d.customer="partner-001";
 assert(d.typedId.value=="000123" && d.typedNumber.value=="000123");
 assert(d.typedCustomerId==CustomerId.fromValue("partner-001"));
 static assert(!is(SalesDocumentId == SalesDocumentNumber));
 static assert(!is(SalesDocumentId == ProductId));
 d.id="123"; assert(d.typedId!=SalesDocumentId.fromValue("000123"));
 OrderRequestLine r; assert(!r.typedProductId.isAssigned); r.product="000123";
 OrderLine l; l.product="000123"; l.number="000009";
 assert(r.typedProductId==l.typedProductId && l.typedMaterialNumber.value=="000009");
}
