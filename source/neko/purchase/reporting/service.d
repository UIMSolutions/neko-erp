module neko.purchase.reporting.service;
import neko.purchase.reporting.model;
import neko.purchase.reporting.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
final class PurchaseReportService {
 private PurchaseReportStore store;private AuthorizationPort access;private ModuleAccess modules;
 this(PurchaseReportStore s,AuthorizationPort a,ModuleAccess m){store=s;access=a;modules=m;}
 PurchaseReport read(string token){
  auto f=access.filter(token,"purchase.reporting.read");auto o=access.filter(token,"purchase.orders.read");auto d=access.filter(token,"purchase.requisitions.read");auto r=access.filter(token,"purchase.rfqs.read");auto q=access.filter(token,"purchase.supplierquotes.read");auto g=access.filter(token,"purchase.receipts.read");
  if(!f.granted||!f.tenant.length||!f.actor.length||!modules.enabled(f.tenant,"purchase"))throw new PurchaseReportForbidden;
  foreach(a;[o,d,r,q,g])if(!a.granted||a.tenant!=f.tenant||a.actor!=f.actor)throw new PurchaseReportForbidden;
  return summarize(store.rows(f,o,d,r,q,g));
 }
}
