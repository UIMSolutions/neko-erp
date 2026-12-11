module neko.sales.domain.model;
import std.algorithm : canFind;
import neko.money.domain.model;
class InvalidOrder : Exception { this(){super("invalid_order");} }
class OrderForbidden : Exception { this(){super("forbidden");} }
class OrderConflict : Exception { this(){super("order_source_changed");} }
struct OrderRequestLine { string product; long quantity; }
struct OrderLine {
 string product, number, name, unit, priceId;
 long quantity, amountMinor, productVersion, priceVersion;
 string taxCode; long taxStarts,taxBps,discountBps;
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
