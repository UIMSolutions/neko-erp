module neko.purchase.requisitions.service;
import neko.purchase.requisitions.model;
import neko.purchase.requisitions.ports;
import neko.authorization.application.ports;
import neko.authorization.domain.model;
import neko.platform.moduleaccess;
import neko.pim.application.service;
import neko.crm.application.ports : IdGenerator;
import std.algorithm : canFind;
import std.datetime : Clock;
import std.string : strip;
final class RequisitionService {
 private RequisitionStore store; private AuthorizationPort access; private ModuleAccess modules; private ProductService products; private IdGenerator ids;
 this(RequisitionStore s,AuthorizationPort a,ModuleAccess m,ProductService p,IdGenerator i){store=s;access=a;modules=m;products=p;ids=i;}
 private AccessFilter checked(string token,string permission){auto f=access.filter(token,"purchase.requisitions."~permission);if(!f.granted||!f.tenant.length||!f.actor.length||!modules.enabled(f.tenant,"purchase"))throw new RequisitionForbidden;return f;}
 Requisition[] list(string token){return store.list(checked(token,"read"));}
 string[] organizations(string token){auto f=checked(token,"create");string[] result;foreach(o;f.organizations)if(f.allows(Resource(f.tenant,o)))result~=o;return result;}
 Requisition create(string token,string org,string purpose,Demand[] demands,string correlation){
  auto f=checked(token,"create");Requisition r;r.id=ids.next();r.organization=org;r.requester=f.actor;r.created=Clock.currTime.toUnixTime();r.purpose=purpose.strip;
  if(!f.allows(Resource(f.tenant,org,r.id)))throw new RequisitionForbidden;
  if(!r.purpose.length||r.purpose.length>500||purpose.canFind('\0')||!demands.length||demands.length>20)throw new InvalidRequisition;
  auto catalog=products.list(token);string[] seen;
  foreach(d;demands){if(d.quantity<1||d.quantity>1000000||d.requiredAt<r.created||d.requiredAt>253402300799L||seen.canFind(d.product))throw new InvalidRequisition;seen~=d.product;bool found;
   foreach(p;catalog)if(p.id==d.product){found=true;if(p.status!="active")throw new InvalidRequisition;r.lines~=RequisitionLine(p.id,p.number,p.name,p.unit,d.quantity,d.requiredAt,p.revision);break;}if(!found)throw new RequisitionForbidden;}
  return store.create(f.tenant,r,correlation);
 }
 void transition(string token,string id,string target,string reason,long revision,string correlation){validateTransition(target,reason,revision);auto right=target=="submitted"?"submit":target=="approved"?"approve":target=="rejected"?"reject":"cancel";store.transition(checked(token,"read"),checked(token,right),id,target,reason,revision,correlation);}
}
