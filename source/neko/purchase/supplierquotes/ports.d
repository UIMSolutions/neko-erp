module neko.purchase.supplierquotes.ports;
import neko.purchase.supplierquotes.model;
import neko.authorization.domain.model;
interface SupplierQuoteStore {
 SupplierQuote[] list(AccessFilter read,AccessFilter rfq,AccessFilter demand,string rfqId);
 SupplierQuote create(AccessFilter write,AccessFilter rfq,AccessFilter demand,SupplierQuote q,string correlation);
}
