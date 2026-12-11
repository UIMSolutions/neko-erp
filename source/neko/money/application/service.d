module neko.money.application.service;
import neko.money.domain.model;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.sales.domain.model : OrderForbidden;
final class CalculationService {
 private AuthorizationPort access; private ModuleAccess modules;
 this(AuthorizationPort a,ModuleAccess m){access=a;modules=m;}
 void check(string token){auto f=access.filter(token,"sales.calculation.use");if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"sales")||!f.allows(Resource(f.tenant,"")))throw new OrderForbidden;}
 Calculation calculate(string token,long unitMinor,long quantity,long discountBps,long taxBps){check(token);return calculateLine(unitMinor,quantity,discountBps,taxBps);}
}
