module neko.purchase.requisitions.ports;
import neko.purchase.requisitions.model;
import neko.authorization.domain.model;
interface RequisitionStore {
 Requisition[] list(AccessFilter read);
 Requisition create(string tenant,Requisition r,string correlation);
 void transition(AccessFilter read,AccessFilter write,string id,string target,string reason,long revision,string correlation);
}
