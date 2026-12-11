module neko.money.taxes.service;
import neko.money.taxes.model;
import neko.money.taxes.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.sales.domain.model : OrderForbidden;
final class TaxService {
 private TaxStore store; private AuthorizationPort access; private ModuleAccess modules;
 this(TaxStore s,AuthorizationPort a,ModuleAccess m){store=s;access=a;modules=m;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"sales")||!f.allows(Resource(f.tenant,"")))throw new OrderForbidden;return f;}
 TaxRate[] list(string token){return store.list(checked(token,"sales.tax.read").tenant);}
 void create(string token,TaxRate r){auto f=checked(token,"sales.tax.manage");checked(token,"sales.tax.read");r.validate();if(!store.create(f.tenant,r))throw new InvalidTax;}
}
