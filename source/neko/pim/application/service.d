module neko.pim.application.service;
import neko.pim.domain.model;
import neko.pim.application.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
import std.string : strip;
class ProductForbidden : Exception { this(){super("forbidden");} }
class ProductConflict : Exception { this(){super("version_conflict");} }
final class ProductService {
 private ProductStore store; private AuthorizationPort access; private ModuleAccess modules; private IdGenerator ids;
 this(ProductStore s, AuthorizationPort a, ModuleAccess m, IdGenerator i){store=s;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"pim"))throw new ProductForbidden;return f;}
 Product[] list(string token){auto f=checked(token,"pim.products.read"); Product[] result; foreach(p;store.list(f))if(f.allows(Resource(f.tenant,p.organization,p.id)))result~=p;return result;}
 Product save(string token,Product p,string correlation){
  p.validate();p.name=p.name.strip;
  if(!p.id.length){if(p.revision!=0 || (p.status.length && p.status!="active"))throw new InvalidProduct;p.status="active";auto f=checked(token,"pim.products.create");if(!f.allows(Resource(f.tenant,p.organization)))throw new ProductForbidden;p.id=ids.next();p.revision=1;return store.create(f.tenant,p,f.actor,correlation);}
  auto f=checked(token,"pim.products.update");
  foreach(old;list(token))if(old.id==p.id && f.allows(Resource(f.tenant,old.organization,old.id))){if(p.revision!=old.revision)throw new ProductConflict;if(!p.status.length)p.status=old.status;if(p.organization!=old.organization || p.unit!=old.unit || !validProductTransition(old.status,p.status) || (old.status=="archived" && (p.name!=old.name || p.kind!=old.kind)))throw new InvalidProduct;p.number=old.number;if(!store.update(f.tenant,p,f.actor,correlation))throw new ProductConflict;p.revision++;return p;}
  throw new ProductForbidden;
 }
}
