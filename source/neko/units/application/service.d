module neko.units.application.service;
import neko.units.domain.model;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.pim.application.service : ProductForbidden;
final class UnitService {
 private AuthorizationPort access; private ModuleAccess modules;
 this(AuthorizationPort a,ModuleAccess m){access=a;modules=m;}
 void check(string token){auto f=access.filter(token,"pim.units.read");if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"pim")||!f.allows(Resource(f.tenant,"")))throw new ProductForbidden;}
 Quantity calculate(string token,string from,string target,long n,long d){check(token);return convert(from,target,n,d);}
}
