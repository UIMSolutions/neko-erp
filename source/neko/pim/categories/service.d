module neko.pim.categories.service;
import neko.pim.categories.model;
import neko.pim.categories.ports;
import neko.pim.application.service;
import neko.pim.domain.model;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.ports : IdGenerator;
final class CategoryService {
 private CategoryStore store; private ProductService products; private AuthorizationPort access; private ModuleAccess modules; private IdGenerator ids;
 this(CategoryStore s,ProductService p,AuthorizationPort a,ModuleAccess m,IdGenerator i){store=s;products=p;access=a;modules=m;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"pim"))throw new ProductForbidden;return f;}
 // Catalog is tenant-wide: only a tenant-wide grant over the root resource permits access.
 private AccessFilter catalog(string token,string permission){auto f=checked(token,permission);if(!f.allows(Resource(f.tenant,"")))throw new ProductForbidden;return f;}
 Category[] list(string token){return store.list(catalog(token,"pim.categories.read").tenant);}
 Category create(string token,Category c){auto f=catalog(token,"pim.categories.manage");list(token);c.validate();c.id=ids.next();if(!store.create(f.tenant,c))throw new InvalidCategory;return c;}
 private Product visible(string token,string id){foreach(p;products.list(token))if(p.id==id)return p;throw new ProductForbidden;}
 string[] assigned(string token,string id){auto f=catalog(token,"pim.categories.read");auto p=visible(token,id);return store.assigned(f.tenant,p.id,p.organization);}
 void assign(string token,string id,string category){auto f=catalog(token,"pim.categories.read");auto p=visible(token,id);auto w=checked(token,"pim.products.update");if(!w.allows(Resource(f.tenant,p.organization,p.id)))throw new ProductForbidden;auto a=checked(token,"pim.categories.assign");if(!a.allows(Resource(f.tenant,p.organization,p.id)))throw new ProductForbidden;if(!store.assign(f.tenant,p.id,p.organization,category))throw new InvalidCategory;}
}
