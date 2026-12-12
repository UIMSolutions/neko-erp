module neko.purchase.receipts.service;
import neko.purchase.receipts.model;
import neko.purchase.receipts.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
final class GoodsReceiptService {
 private GoodsReceiptStore store;private AuthorizationPort access;private ModuleAccess modules;private IdGenerator ids;
 this(GoodsReceiptStore s,AuthorizationPort a,ModuleAccess m,IdGenerator i){store=s;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"purchase"))throw new GoodsReceiptForbidden;return f;}
 RemainingLine[] remaining(string token,string orderId){return store.remaining(checked(token,"purchase.receipts.read"),checked(token,"purchase.orders.read"),orderId);}
 GoodsReceipt[] list(string token,string orderId){return store.list(checked(token,"purchase.receipts.read"),checked(token,"purchase.orders.read"),orderId);}
 void transition(string token,string orderId,string id,string target,long revision,string reason,string correlation,string warehouse="",string location=""){
  import std.string : strip; reason=reason.strip;validateGoodsReceiptTransition(orderId,id,target,revision,reason);
  auto permission=target=="posted"?"purchase.receipts.post":"purchase.receipts.cancel";
  AccessFilter stock,warehouses,locations,products;
  if(target=="posted"){import std.algorithm : canFind;if(!warehouse.length||warehouse.length>64||warehouse.canFind('\0')||!location.length||location.length>64||location.canFind('\0'))throw new InvalidGoodsReceipt;stock=checked(token,"inventory.stock.post");warehouses=checked(token,"inventory.warehouses.read");locations=checked(token,"inventory.locations.read");products=checked(token,"pim.products.read");if(!modules.enabled(stock.tenant,"inventory")||!modules.enabled(stock.tenant,"pim"))throw new GoodsReceiptForbidden;}
  store.transition(checked(token,"purchase.receipts.read"),checked(token,"purchase.orders.read"),checked(token,permission),orderId,id,target,revision,reason,correlation,warehouse,location,stock,warehouses,locations,products);
 }
 GoodsReceipt create(string token,string orderId,GoodsReceiptLine[] lines,string correlation){validateGoodsReceipt(orderId,lines);GoodsReceipt d;d.id=ids.next();d.orderId=orderId;d.lines=lines;return store.create(checked(token,"purchase.receipts.read"),checked(token,"purchase.orders.read"),checked(token,"purchase.receipts.create"),d,correlation);}
}
