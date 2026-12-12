module neko.sales.deliveries.ports;
import neko.sales.deliveries.model;
import neko.authorization.domain.model;
import neko.inventory.model : ReservationTarget;
struct ReservationAccess { AccessFilter stock,warehouse,location,product; }
interface DeliveryStore {
 RemainingLine[] remaining(AccessFilter read,AccessFilter orderRead,string orderId);
 Delivery[] list(AccessFilter read,AccessFilter orderRead,string orderId);
 void transition(AccessFilter read,AccessFilter orderRead,AccessFilter write,string orderId,string id,string target,long revision,string reason,string correlation, ReservationTarget[] targets = null, ReservationAccess rights = ReservationAccess.init);
 Delivery create(AccessFilter read,AccessFilter orderRead,AccessFilter write,Delivery delivery,string correlation);
}
