module neko.sales.quotations.ports;
import neko.sales.domain.model;
import neko.authorization.domain.model;
interface QuotationStore {
 string transition(AccessFilter read,AccessFilter write,AccessFilter orderCreate,string id,string target,long revision,string orderId,string correlation);
 SalesOrder[] list(AccessFilter filter);
 SalesOrder create(string tenant,SalesOrder order,string actor,string correlation);
}
