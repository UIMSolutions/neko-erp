module neko.purchase.rfq.ports;
import neko.purchase.rfq.model;
import neko.authorization.domain.model;
interface RfqStore {
 Rfq[] list(AccessFilter read,AccessFilter demand);
 Rfq create(AccessFilter write,AccessFilter demand,Rfq r,string correlation);
}
