module neko.purchase.supplierquotes.model;
import neko.money.domain.model : isSupportedCurrency;
import std.algorithm : canFind;
class InvalidSupplierQuote : Exception { this(){super("invalid_supplier_quote");} }
class SupplierQuoteForbidden : Exception { this(){super("forbidden");} }
class SupplierQuoteConflict : Exception { this(){super("supplier_quote_conflict");} }
struct SupplierQuoteLine { long lineNo,quantity,amountMinor,leadDays; }
struct SupplierQuote { string id,number,rfqId,supplier,supplierName,currency; long created,validUntil; SupplierQuoteLine[] lines;
 long total() const { if(!lines.length||lines.length>20)throw new InvalidSupplierQuote; long sum;long[] seen;foreach(l;lines){if(l.lineNo<1||l.lineNo>20||seen.canFind(l.lineNo)||l.quantity<1||l.quantity>1000000||l.amountMinor<0||l.amountMinor>1000000000000L||l.leadDays<0||l.leadDays>3650)throw new InvalidSupplierQuote;seen~=l.lineNo;auto n=l.quantity*l.amountMinor;if(n>long.max-sum)throw new InvalidSupplierQuote;sum+=n;}return sum; }
 void validate() const {if(!rfqId.length||!supplier.length||!isSupportedCurrency(currency)||validUntil<=created||validUntil>253402300799L)throw new InvalidSupplierQuote;total();}
}
unittest { SupplierQuote q;q.lines=[SupplierQuoteLine(1,10,123,5)];assert(q.total()==1230); }
