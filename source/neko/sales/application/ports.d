module neko.sales.application.ports;
import neko.sales.domain.model;
import neko.authorization.domain.model;
interface OrderStore {
 SalesOrder[] list(AccessFilter filter);
 void transition(AccessFilter filter,string id,string target,string reason,long revision,string correlation);
 SalesOrder create(string tenant,SalesOrder order,string actor,string correlation);
}
