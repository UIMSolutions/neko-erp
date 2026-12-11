module neko.purchase.application.ports;
import neko.purchase.domain.model;
import neko.authorization.domain.model;
interface PurchaseStore {
 PurchaseOrder award(AccessFilter[] filters,string id,long version,string reason,string orderId,string correlation);
 PurchaseRequestLine[] demand(AccessFilter read,AccessFilter convert,string id,long version);
 void transition(AccessFilter read,AccessFilter write,string id,string target,string reason,long version,string correlation);
 PurchaseOrder[] list(AccessFilter filter);
 PurchaseOrder create(string tenant,PurchaseOrder order,string actor,string correlation,AccessFilter read=AccessFilter.init,AccessFilter convert=AccessFilter.init,long version=0);
}
