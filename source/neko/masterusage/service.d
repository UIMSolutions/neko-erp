module neko.masterusage.service;
import neko.masterusage.ports;
import neko.crm.application.service;
import neko.pim.application.service;
class UsageForbidden : Exception { this(){super("forbidden");} }
final class MasterUsageService {
 private MasterUsageStore store; private CustomerService customers; private ProductService products;
 this(MasterUsageStore s, CustomerService c, ProductService p){store=s;customers=c;products=p;}
 UsageEntry[] report(string token,string tenant,string kind,string id){
  if(!tenant.length || !id.length || id.length>128)throw new UsageForbidden;
  if(kind=="partner"){foreach(c;customers.list(token))if(c.id==id)return store.references(tenant,kind,id);}
  if(kind=="product" && products !is null){foreach(p;products.list(token))if(p.id==id)return store.references(tenant,kind,id);}
  throw new UsageForbidden;
 }
}
