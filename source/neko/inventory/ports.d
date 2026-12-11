module neko.inventory.ports;
import neko.inventory.model;
import neko.authorization.domain.model;
interface InventoryStore {
 LedgerPage history(AccessFilter read,AccessFilter warehouseRead,AccessFilter locationRead,AccessFilter productRead,LedgerQuery q);
 StockBalance[] balances(AccessFilter read,AccessFilter warehouseRead,AccessFilter locationRead,AccessFilter productRead,string warehouse,string location);
 StockMovement post(AccessFilter write,AccessFilter warehouseRead,AccessFilter locationRead,AccessFilter productRead,StockMovement movement,string correlation);
 Warehouse[] warehouses(AccessFilter read);
 Location[] locations(AccessFilter read,AccessFilter warehouseRead,string warehouse);
 Warehouse createWarehouse(AccessFilter write,Warehouse w,string correlation);
 Location createLocation(AccessFilter write,AccessFilter warehouseRead,Location l,string correlation);
}
