module neko.purchase.rfq.service;
import neko.purchase.rfq.model;
import neko.purchase.rfq.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.crm.application.service;
import neko.crm.application.ports : IdGenerator;
import std.datetime : Clock;
final class RfqService {
 private RfqStore store; private AuthorizationPort access; private ModuleAccess modules; private CustomerService customers; private IdGenerator ids;
 this(RfqStore s,AuthorizationPort a,ModuleAccess m,CustomerService c,IdGenerator i){store=s;access=a;modules=m;customers=c;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,permission);if(!f.granted||!f.tenant.length||!f.actor.length||!modules.enabled(f.tenant,"purchase"))throw new RfqForbidden;return f;}
 Rfq[] list(string token){return store.list(checked(token,"purchase.rfqs.read"),checked(token,"purchase.requisitions.read"));}
 Rfq create(string token,string requisition,string[] suppliers,long deadline,string correlation){
 auto f=checked(token,"purchase.rfqs.create"),d=checked(token,"purchase.requisitions.read");Rfq r;r.id=ids.next();r.requisitionId=requisition;r.created=Clock.currTime.toUnixTime();r.deadline=deadline;validateRfq(requisition,suppliers,r.created,deadline);
 auto partners=customers.list(token);foreach(id;suppliers){bool found;foreach(c;partners)if(c.id==id){found=true;if(c.status!="active"||(c.role!="supplier"&&c.role!="both"))throw new InvalidRfq;r.suppliers~=InvitedSupplier(c.id,c.name,c.revision);break;}if(!found)throw new RfqForbidden;}
 return store.create(f,d,r,correlation);
 }
}
