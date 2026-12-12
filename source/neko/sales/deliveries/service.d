module neko.sales.deliveries.service;
import neko.sales.deliveries.model;
import neko.inventory.model : ReservationTarget, validReservationTargets;
import neko.sales.deliveries.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
final class DeliveryService {
 private DeliveryStore store;private AuthorizationPort access;private ModuleAccess modules;private IdGenerator ids;
 this(DeliveryStore s,AuthorizationPort a,ModuleAccess m,IdGenerator i){store=s;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"sales"))throw new DeliveryForbidden;return f;}
 RemainingLine[] remaining(string token,string orderId){return store.remaining(checked(token,"sales.deliveries.read"),checked(token,"sales.orders.read"),orderId);}
 Delivery[] list(string token,string orderId){return store.list(checked(token,"sales.deliveries.read"),checked(token,"sales.orders.read"),orderId);}
 void transition(string token,string orderId,string id,string target,long revision,string reason,string correlation,ReservationTarget[] targets=null){
  import std.string : strip; reason=reason.strip;validateDeliveryTransition(orderId,id,target,revision,reason);
  auto permission=target=="released"?"sales.deliveries.release":target=="shipped"?"sales.deliveries.ship":"sales.deliveries.cancel";
  ReservationAccess rights;
  if(targets.length){
   if(target!="released"||!validReservationTargets(id,targets))throw new InvalidDelivery;
   rights=ReservationAccess(checked(token,"inventory.stock.post"),checked(token,"inventory.warehouses.read"),checked(token,"inventory.locations.read"),checked(token,"pim.products.read"));
   if(!modules.enabled(rights.stock.tenant,"inventory"))throw new DeliveryForbidden;
  }
  store.transition(checked(token,"sales.deliveries.read"),checked(token,"sales.orders.read"),checked(token,permission),orderId,id,target,revision,reason,correlation,targets,rights);
 }
 Delivery create(string token,string orderId,DeliveryLine[] lines,string correlation){validateDelivery(orderId,lines);Delivery d;d.id=ids.next();d.orderId=orderId;d.lines=lines;return store.create(checked(token,"sales.deliveries.read"),checked(token,"sales.orders.read"),checked(token,"sales.deliveries.create"),d,correlation);}
}
