module neko.sales.quotations.service;
import neko.money.domain.model : isSupportedCurrency;
import neko.sales.domain.model;
import neko.sales.quotations.ports;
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
final class QuotationService {
 private QuotationStore store; private AuthorizationPort access; private ModuleAccess modules; private CustomerService customers; private ProductService products; private PriceService prices; private IdGenerator ids;
 this(QuotationStore s,AuthorizationPort a,ModuleAccess m,CustomerService c,ProductService p,PriceService pr,IdGenerator i){store=s;access=a;modules=m;customers=c;products=p;prices=pr;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"sales"))throw new OrderForbidden;return f;}
 string transition(string token,string id,string target,long revision,string correlation){
  if(!id.length||revision<1||revision==long.max||!["released","rejected","converted"].canFind(target))throw new InvalidOrder;
  auto r=checked(token,"sales.quotations.read");auto w=checked(token,target=="released"?"sales.quotations.release":target=="rejected"?"sales.quotations.reject":"sales.quotations.convert");
  AccessFilter c;if(target=="converted")c=checked(token,"sales.orders.create");
  return store.transition(r,w,c,id,target,revision,ids.next(),correlation);
 }
 SalesOrder[] list(string token){return store.list(checked(token,"sales.quotations.read"));}
 SalesOrder create(string token,string customer,string currency,OrderRequestLine[] requested,long validUntil,string correlation,string taxCode="",long discountBps=0,DocumentAddresses addresses=DocumentAddresses.init){
  auto f=checked(token,"sales.quotations.create");
  if(!isSupportedCurrency(currency)||!requested.length||requested.length>20)throw new InvalidOrder;
  addresses.validate(); SalesOrder o;o.addresses=addresses;o.id=ids.next();o.currency=currency;o.created=Clock.currTime.toUnixTime();
  if(validUntil<=o.created || validUntil-o.created>366L*86400)throw new InvalidOrder; o.validUntil=validUntil;
  foreach(c;customers.list(token))if(c.id==customer){if(c.status!="active"||!["customer","both"].canFind(c.role))throw new InvalidOrder;o.customer=c.id;o.customerName=c.name;o.customerVersion=c.revision;o.organization=c.organization;break;}
  if(!o.customer.length||!f.allows(Resource(f.tenant,o.organization)))throw new OrderForbidden;
  auto catalog=products.list(token);string[] seen;
  foreach(r;requested){if(r.quantity<1||r.quantity>1000000||seen.canFind(r.product))throw new InvalidOrder;seen~=r.product;bool found;
   foreach(p;catalog)if(p.id==r.product){found=true;if(p.status!="active")throw new InvalidOrder;auto price=resolve(prices.list(token,p.id),"sales",currency,r.quantity,o.created);if(!price.id.length)throw new InvalidOrder;o.lines~=OrderLine(p.id,p.number,p.name,p.unit,price.id,r.quantity,price.amountMinor,p.revision,price.revision);break;}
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
