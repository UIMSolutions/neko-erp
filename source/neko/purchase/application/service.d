module neko.purchase.application.service;
import neko.money.domain.model : isSupportedCurrency;
import neko.purchase.domain.model;
import neko.pim.domain.model : ProductId;
import neko.crm.domain.customer : CustomerId;
import neko.purchase.application.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.crm.application.service;
import neko.crm.application.ports : IdGenerator;
import neko.pim.application.service;
import neko.pim.suppliers.service;
import neko.pim.suppliers.model : Supplier;
import neko.pim.prices.service;
import neko.pim.prices.model : resolve;
import neko.platform.moduleaccess;
import std.algorithm : canFind;
import std.datetime : Clock;
final class PurchaseService {
 private PurchaseStore store; private AuthorizationPort access; private ModuleAccess modules; private CustomerService customers; private ProductService products; private SupplierService suppliers; private PriceService prices; private IdGenerator ids;
 this(PurchaseStore s,AuthorizationPort a,ModuleAccess m,CustomerService c,ProductService p,SupplierService su,PriceService pr,IdGenerator i){store=s;access=a;modules=m;customers=c;products=p;suppliers=su;prices=pr;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"purchase"))throw new PurchaseForbidden;return f;}
 PurchaseOrder[] list(string token){return store.list(checked(token,"purchase.orders.read"));}
 void transition(string token,string id,string target,string reason,long revision,string correlation){
  validatePurchaseTransition(target,reason,revision);
  auto read=checked(token,"purchase.orders.read");auto write=checked(token,target=="released"?"purchase.orders.release":"purchase.orders.cancel");
  store.transition(read,write,id,target,reason,revision,correlation);
 }
 PurchaseOrder award(string token,string id,long revision,string reason,string correlation){
  import std.string : strip;
  if(!id.length||revision<1||revision==long.max||!reason.strip.length||reason.length>500||reason.canFind('\0'))throw new InvalidPurchase;
  AccessFilter[] fs;
  foreach(p;["purchase.supplierquotes.read","purchase.supplierquotes.award","purchase.rfqs.read","purchase.requisitions.read","purchase.requisitions.convert","purchase.orders.create","crm.customers.read","pim.products.read","pim.suppliers.read"])fs~=checked(token,p);
  if(!modules.enabled(fs[0].tenant,"crm")||!modules.enabled(fs[0].tenant,"pim"))throw new PurchaseForbidden;
  return store.award(fs,id,revision,reason,ids.next(),correlation);
 }
 PurchaseOrder convert(string token,string id,long revision,string supplier,string currency,string correlation){
  if(!id.length||revision<1||revision==long.max)throw new InvalidPurchase;
  auto read=checked(token,"purchase.requisitions.read"), right=checked(token,"purchase.requisitions.convert");
  auto f=checked(token,"purchase.orders.create");
  if(read.tenant!=f.tenant||right.tenant!=f.tenant||read.actor!=f.actor||right.actor!=f.actor)throw new PurchaseForbidden;
  auto requested=store.demand(read,right,id,revision);
  return create(token,supplier,currency,requested,correlation,id,read,right,revision);
 }
 PurchaseOrder create(string token,string supplier,string currency,PurchaseRequestLine[] requested,string correlation,string requisitionId="",AccessFilter read=AccessFilter.init,AccessFilter convert=AccessFilter.init,long revision=0){
  auto f=checked(token,"purchase.orders.create");
  if(!isSupportedCurrency(currency)||!requested.length||requested.length>20)throw new InvalidPurchase;
  PurchaseOrder o;o.id=ids.next();o.currency=currency;o.created=Clock.currTime.toUnixTime();
  auto requestedPartner=supplier.length ? CustomerId.fromValue(supplier) : CustomerId.init;
  foreach(c;customers.list(token))if(c.typedId==requestedPartner){if(c.status!="active"||!["supplier","both"].canFind(c.role))throw new InvalidPurchase;o.supplier=c.id;o.supplierName=c.name;o.supplierVersion=c.revision;o.organization=c.organization;break;}
  if(!o.supplier.length||!f.allows(Resource(f.tenant,o.organization,o.id)))throw new PurchaseForbidden;
  auto catalog=products.list(token);ProductId[] seen;
  foreach(r;requested){auto requestedProduct=r.typedProductId;if(r.quantity<1||r.quantity>1000000||seen.canFind(requestedProduct))throw new InvalidPurchase;seen~=requestedProduct;bool found;
   foreach(p;catalog)if(p.typedId==requestedProduct){found=true;if(p.status!="active")throw new InvalidPurchase;
    Supplier relation;foreach(s;suppliers.list(token,p.id))if(s.partner==supplier){relation=s;break;}
    if(!relation.id.length||r.quantity<relation.minimum)throw new InvalidPurchase;
    auto price=resolve(prices.list(token,p.id),"purchase",currency,r.quantity,o.created);if(!price.id.length)throw new InvalidPurchase;
    o.lines~=PurchaseLine(p.id,p.number,p.name,p.unit,price.id,relation.id,relation.sku,r.quantity,price.amountMinor,relation.leadDays,relation.minimum,p.revision,price.revision,relation.revision);break;}
   if(!found)throw new PurchaseForbidden;
  }
  o.requisitionId=requisitionId;o.total();return store.create(f.tenant,o,f.actor,correlation,read,convert,revision);
 }
}
