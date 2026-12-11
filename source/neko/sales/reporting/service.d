module neko.sales.reporting.service;
import neko.sales.reporting.model;
import neko.sales.reporting.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
final class ReportService {
 private ReportStore store;private AuthorizationPort access;private ModuleAccess modules;
 this(ReportStore s,AuthorizationPort a,ModuleAccess m){store=s;access=a;modules=m;}
 SalesReport read(string token){
  auto f=access.filter(token,"sales.reporting.read");auto o=access.filter(token,"sales.orders.read");auto q=access.filter(token,"sales.quotations.read");auto d=access.filter(token,"sales.deliveries.read");
  if(!f.granted||!f.tenant.length||!modules.enabled(f.tenant,"sales")||!o.granted||!q.granted||!d.granted||o.tenant!=f.tenant||q.tenant!=f.tenant||d.tenant!=f.tenant)throw new ReportForbidden;
  return summarize(store.rows(f,o,q,d));
 }
}
