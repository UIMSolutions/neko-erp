module neko.sales.application.service;
import neko.money.domain.model : isSupportedCurrency;
import neko.sales.domain.model;
import neko.pim.domain.model : ProductId;
import neko.crm.domain.customer : CustomerId;
import neko.sales.application.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.crm.application.service;
import neko.crm.application.ports : IdGenerator;
import neko.pim.application.service;
import neko.pim.prices.service;
import neko.pim.prices.model : resolve;
import neko.platform.moduleaccess;
import std.algorithm : canFind;
import std.datetime : Clock;
final class OrderService {
 private OrderStore store; private AuthorizationPort access; private ModuleAccess modules; private CustomerService customers; private ProductService products; private PriceService prices; private IdGenerator ids;
 this(OrderStore s,AuthorizationPort a,ModuleAccess m,CustomerService c,ProductService p,PriceService pr,IdGenerator i){store=s;access=a;modules=m;customers=c;products=p;prices=pr;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"sales"))throw new OrderForbidden;return f;}
 SalesOrder[] list(string token){return store.list(checked(token,"sales.orders.read"));}
 void transition(string token,string id,string target,string reason,long revision,string correlation){
  validateOrderTransition(target,reason,revision);
  auto read=checked(token,"sales.orders.read");auto f=checked(token,target=="released"?"sales.orders.release":"sales.orders.cancel");
  auto requestedId=id.length ? SalesDocumentId.fromValue(id) : SalesDocumentId.init;
  foreach(o;store.list(read))if(o.typedId==requestedId){if(!f.allows(Resource(f.tenant,o.organization,o.id)))throw new OrderForbidden;if(o.revision!=revision||!validOrderTransition(o.status,target))throw new OrderConflict;store.transition(f,id,target,reason,revision,correlation);return;}
  throw new OrderForbidden;
 }
 SalesOrder create(string token,string customer,string currency,OrderRequestLine[] requested,string correlation,string taxCode="",long discountBps=0,DocumentAddresses addresses=DocumentAddresses.init){
  auto f=checked(token,"sales.orders.create");
  if(!isSupportedCurrency(currency)||!requested.length||requested.length>20)throw new InvalidOrder;
  addresses.validate(); SalesOrder o;o.addresses=addresses;o.id=ids.next();o.currency=currency;o.created=Clock.currTime.toUnixTime();
  auto requestedPartner=customer.length ? CustomerId.fromValue(customer) : CustomerId.init;
  foreach(c;customers.list(token))if(c.typedId==requestedPartner){if(c.status!="active"||!["customer","both"].canFind(c.role))throw new InvalidOrder;o.customer=c.id;o.customerName=c.name;o.customerVersion=c.revision;o.organization=c.organization;break;}
  if(!o.customer.length||!f.allows(Resource(f.tenant,o.organization)))throw new OrderForbidden;
  auto catalog=products.list(token);ProductId[] seen;
  foreach(r;requested){auto requestedProduct=r.typedProductId;if(r.quantity<1||r.quantity>1000000||seen.canFind(requestedProduct))throw new InvalidOrder;seen~=requestedProduct;bool found;
   foreach(p;catalog)if(p.typedId==requestedProduct){found=true;if(p.status!="active")throw new InvalidOrder;auto price=resolve(prices.list(token,p.id),"sales",currency,r.quantity,o.created);if(!price.id.length)throw new InvalidOrder;o.lines~=OrderLine(p.id,p.number,p.name,p.unit,price.id,r.quantity,price.amountMinor,p.revision,price.revision);break;}
   if(!found)throw new OrderForbidden;
  }
  if(taxCode.length){auto tax=checked(token,"sales.tax.read");if(!tax.allows(Resource(f.tenant,"")))throw new OrderForbidden;
   if(taxCode.length>32||discountBps<0||discountBps>10000)throw new InvalidOrder;
   foreach(c;taxCode)if(!((c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'))throw new InvalidOrder;
   if(discountBps && !checked(token,"sales.discounts.apply").allows(Resource(f.tenant,o.organization)))throw new OrderForbidden;
   foreach(ref l;o.lines){l.taxCode=taxCode;l.discountBps=discountBps;}
  }else if(discountBps)throw new InvalidOrder;
  o.total();return store.create(f.tenant,o,f.actor,correlation);
 }
}

unittest {
 import std.exception : assertThrown;
 final class TestStore : OrderStore {
  SalesOrder[] records;
  string transitioned;
  SalesOrder[] list(AccessFilter filter) { return records.dup; }
  void transition(AccessFilter filter,string id,string target,string reason,long revision,string correlation) {
   transitioned=id;
  }
  SalesOrder create(string tenant,SalesOrder order,string actor,string correlation) { return order; }
 }
 final class TestAuthorization : AuthorizationPort {
  string[] denied;
  AccessFilter filter(string token,string permission) {
   auto f=AccessFilter("a",permission,true,["sales"]); f.deniedIds=denied; return f;
  }
 }
 auto store=new TestStore;
 auto auth=new TestAuthorization;
 auto service=new OrderService(store,auth,new AlwaysEnabled,null,null,null,null);
 SalesOrder first,second;
 first.id="000123"; first.organization="sales"; first.revision=1;
 second.id="123"; second.organization="sales"; second.revision=2;
 store.records=[first,second];
 service.transition("token","000123","released","",1,"request");
 assert(store.transitioned=="000123");
 assertThrown!OrderConflict(service.transition("token","123","released","",1,"request"));
 auth.denied=["000123"];
 store.transitioned="";
 assertThrown!OrderForbidden(service.transition("token","000123","released","",1,"request"));
 assert(store.transitioned=="");
}
