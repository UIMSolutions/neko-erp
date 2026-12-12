module neko.purchase.receipts.ports;
import neko.purchase.receipts.model;
import neko.authorization.domain.model;
interface GoodsReceiptStore {
 RemainingLine[] remaining(AccessFilter read,AccessFilter orderRead,string orderId);
 GoodsReceipt[] list(AccessFilter read,AccessFilter orderRead,string orderId);
 void transition(AccessFilter read,AccessFilter orderRead,AccessFilter write,string orderId,string id,string target,long revision,string reason,string correlation,string warehouse,string location,AccessFilter stock,AccessFilter warehouses,AccessFilter locations,AccessFilter products);
 GoodsReceipt create(AccessFilter read,AccessFilter orderRead,AccessFilter write,GoodsReceipt delivery,string correlation);
}
