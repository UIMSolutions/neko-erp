module neko.pim.suppliers.service;
import neko.pim.suppliers.model;
import neko.pim.suppliers.ports;
import neko.pim.application.service;
import neko.pim.domain.model;
import neko.crm.application.service;
import neko.crm.domain.customer;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
final class SupplierService {
 private CustomerService customers; private SupplierStore store; private ProductService products; private AuthorizationPort access; private ModuleAccess modules; private IdGenerator ids;
 this(SupplierStore s,ProductService p,AuthorizationPort a,ModuleAccess m,IdGenerator i,CustomerService c){customers=c;store=s;products=p;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission,Product p){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"pim")||!f.allows(Resource(f.tenant,p.organization,p.id)))throw new ProductForbidden;return f;}
 private Product visible(string token,string id){foreach(p;products.list(token))if(p.id==id)return p;throw new ProductForbidden;}
 Supplier[] list(string token,string id){auto p=visible(token,id);auto f=checked(token,"pim.suppliers.read",p);auto partners=customers.list(token); Supplier[] result; foreach(v;store.list(f.tenant,p.id,p.organization)) foreach(c;partners) if(c.id==v.partner) result~=v; return result;}
 Supplier save(string token,Supplier v){v.validate();auto p=visible(token,v.product);checked(token,"pim.suppliers.read",p);checked(token,"pim.products.update",p);auto f=checked(token,"pim.suppliers.manage",p);if(!v.id.length){if(v.revision!=0)throw new InvalidSupplier;v.id=ids.next();}else if(v.revision==0)throw new InvalidSupplier;Customer partner; foreach(c;customers.list(token)) if(c.id==v.partner) partner=c; if(!partner.id.length||partner.status!="active"||(partner.role!="supplier"&&partner.role!="both"))throw new ProductForbidden; if(!store.save(f.tenant,p.organization,partner.organization,v))throw new ProductConflict;v.revision++;return v;}
}
