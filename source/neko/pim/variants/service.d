module neko.pim.variants.service;
import neko.pim.variants.model;
import neko.pim.variants.ports;
import neko.pim.application.service;
import neko.pim.domain.model;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
final class VariantService {
 private VariantStore store; private ProductService products; private AuthorizationPort access; private ModuleAccess modules; private IdGenerator ids;
 this(VariantStore s,ProductService p,AuthorizationPort a,ModuleAccess m,IdGenerator i){store=s;products=p;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission,Product p){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"pim")||!f.allows(Resource(f.tenant,p.organization,p.id)))throw new ProductForbidden;return f;}
 private Product visible(string token,string id){foreach(p;products.list(token))if(p.id==id)return p;throw new ProductForbidden;}
 Variant[] list(string token,string id){auto p=visible(token,id);auto f=checked(token,"pim.variants.read",p);return store.list(f.tenant,p.id,p.organization);}
 Variant save(string token,Variant v){v.validate();auto p=visible(token,v.product);checked(token,"pim.variants.read",p);checked(token,"pim.products.update",p);auto f=checked(token,"pim.variants.manage",p);if(!v.id.length){if(v.revision!=0)throw new InvalidVariant;v.id=ids.next();}else if(v.revision==0)throw new InvalidVariant;if(!store.save(f.tenant,p.organization,v))throw new ProductConflict;v.revision++;return v;}
}
