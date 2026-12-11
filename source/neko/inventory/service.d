module neko.inventory.service;
import neko.inventory.model;
import neko.inventory.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
import std.string : strip;
import std.algorithm : canFind;
final class InventoryService {
 private InventoryStore store; private AuthorizationPort access; private ModuleAccess modules; private IdGenerator ids;
 this(InventoryStore s,AuthorizationPort a,ModuleAccess m,IdGenerator i){store=s;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!f.actor.length||!modules.enabled(f.tenant,"inventory"))throw new InventoryForbidden;return f;}
 LedgerPage history(string token,LedgerQuery q){if(!validLedgerQuery(q))throw new InvalidInventory;return store.history(checked(token,"inventory.stock.read"),checked(token,"inventory.warehouses.read"),checked(token,"inventory.locations.read"),checked(token,"pim.products.read"),q);}
 StockBalance[] balances(string token,string warehouse,string location){if(!validInventoryId(warehouse)||!validInventoryId(location))throw new InvalidInventory;return store.balances(checked(token,"inventory.stock.read"),checked(token,"inventory.warehouses.read"),checked(token,"inventory.locations.read"),checked(token,"pim.products.read"),warehouse,location);}
 StockMovement post(string token,string warehouse,string location,string product,long quantity,string reason,string correlation,string requestKey=""){if(requestKey.length>64||requestKey.canFind('\0')||requestKey.strip!=requestKey)throw new InvalidInventory;if(!validMovement(quantity,reason)||!warehouse.length||!location.length||!product.length||warehouse.length>64||location.length>64||product.length>64||warehouse.canFind('\0')||location.canFind('\0')||product.canFind('\0'))throw new InvalidInventory;StockMovement m;m.id=ids.next();m.warehouseId=warehouse;m.locationId=location;m.product=product;m.quantity=quantity;m.reason=reason.strip;m.requestKey=requestKey;return store.post(checked(token,"inventory.stock.post"),checked(token,"inventory.warehouses.read"),checked(token,"inventory.locations.read"),checked(token,"pim.products.read"),m,correlation);}
 Warehouse[] warehouses(string token){return store.warehouses(checked(token,"inventory.warehouses.read"));}
 Location[] locations(string token,string warehouse){if(!validInventoryId(warehouse))throw new InvalidInventory;return store.locations(checked(token,"inventory.locations.read"),checked(token,"inventory.warehouses.read"),warehouse);}
 Warehouse createWarehouse(string token,string name,string organization,string correlation){auto f=checked(token,"inventory.warehouses.create");if(!validName(name)||organization.length>200||organization.canFind('\0'))throw new InvalidInventory;if(!f.allows(Resource(f.tenant,organization)))throw new InventoryForbidden;return store.createWarehouse(f,Warehouse(ids.next(),"",name.strip,organization),correlation);}
 Location createLocation(string token,string warehouse,string parent,string name,string kind,string correlation){if(!warehouse.length||warehouse.length>64||parent.length>64||warehouse.canFind('\0')||parent.canFind('\0')||!validName(name)||!validKind(kind))throw new InvalidInventory;return store.createLocation(checked(token,"inventory.locations.create"),checked(token,"inventory.warehouses.read"),Location(ids.next(),"",warehouse,parent,name.strip,kind),correlation);}
}
