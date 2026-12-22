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
  if(!p.typedId.isAssigned){if(p.revision!=0 || (p.status.length && p.status!="active"))throw new InvalidProduct;p.status="active";auto f=checked(token,"pim.products.create");if(!f.allows(Resource(f.tenant,p.organization)))throw new ProductForbidden;p.id=ids.next();p.revision=1;return store.create(f.tenant,p,f.actor,correlation);}
  auto f=checked(token,"pim.products.update");
  auto requestedId = p.typedId;
  foreach(old;list(token))if(old.typedId==requestedId && f.allows(Resource(f.tenant,old.organization,old.id))){if(p.revision!=old.revision)throw new ProductConflict;if(!p.status.length)p.status=old.status;if(p.organization!=old.organization || p.unit!=old.unit || !validProductTransition(old.status,p.status) || (old.status=="archived" && (p.name!=old.name || p.kind!=old.kind)))throw new InvalidProduct;p.number=old.number;if(!store.update(f.tenant,p,f.actor,correlation))throw new ProductConflict;p.revision++;return p;}
  throw new ProductForbidden;
 }
}

unittest {
 import std.exception : assertThrown;
 final class TestStore : ProductStore {
  Product[][string] products;
  string updatedTenant;
  Product[] list(AccessFilter filter) { return products.get(filter.tenant, []).dup; }
  Product create(string tenant, Product p, string actor, string correlation) {
   p.number = "000456"; products[tenant] ~= p; return p;
  }
  bool update(string tenant, Product p, string actor, string correlation) {
   foreach (ref old; products[tenant]) if (old.id == p.id) {
    updatedTenant = tenant; old = p; old.revision++; return true;
   }
   return false;
  }
 }
 final class TestAuthorization : AuthorizationPort {
  string tenant = "a";
  string[] denied;
  AccessFilter filter(string token, string permission) {
   auto f = AccessFilter(tenant, permission, true, ["sales"]);
   f.deniedIds = denied;
   return f;
  }
 }
 final class TestIds : IdGenerator { string next() { return "new-product"; } }
 auto store = new TestStore;
 auto auth = new TestAuthorization;
 auto service = new ProductService(store, auth, new AlwaysEnabled, new TestIds);
 store.products["a"] = [Product("000123", "000001", "A", "sales", "goods", "EA", 1, "active"),
                       Product("123", "000002", "Other", "sales", "goods", "EA", 1, "active")];
 store.products["b"] = [Product("000123", "000003", "B", "sales", "goods", "EA", 1, "active")];
 auto p = store.products["a"][0]; p.name = "Updated"; p.number = "ignored";
 auto updated = service.save("token", p, "request");
 assert(updated.id == "000123" && updated.typedNumber.value == "000001" && updated.revision == 2);
 assert(store.updatedTenant == "a" && store.products["a"][1].name == "Other" && store.products["b"][0].name == "B");
 assertThrown!ProductConflict(service.save("token", p, "request"));
 p.revision = 2; auth.denied = ["000123"];
 assertThrown!ProductForbidden(service.save("token", p, "request"));
 auth.denied = [];
 auto created = service.save("token", Product("", "", "New", "sales", "goods", "EA", 0), "request");
 assert(created.typedId.value == "new-product" && created.typedNumber.value == "000456");
}
