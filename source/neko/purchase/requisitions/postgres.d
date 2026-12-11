module neko.purchase.requisitions.postgres;
import neko.purchase.requisitions.model;
import neko.purchase.requisitions.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresRequisitions : RequisitionStore {
 private Postgres db; private PostgresNumberRange numbers; private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 Requisition[] list(AccessFilter f){Requisition[] result;if(!f.granted||!f.tenant.length)return result;
 foreach(org;f.organizations)foreach(a;db.scopedQuery(f.tenant,"SELECT id,number,organization,requester,purpose,created,status,version,reason FROM purchase_requisitions WHERE tenant=$1 AND organization=$2 ORDER BY created DESC,id LIMIT 100",[f.tenant,org])){
 if(!f.allows(Resource(f.tenant,a[2],a[0])))continue;Requisition r;r.id=a[0];r.number=a[1];r.organization=a[2];r.requester=a[3];r.purpose=a[4];r.created=to!long(a[5]);r.status=a[6];r.revision=to!long(a[7]);r.reason=a[8];
 foreach(l;db.scopedQuery(f.tenant,"SELECT product,product_number,product_name,unit,quantity,required_at FROM purchase_requisition_lines WHERE tenant=$1 AND requisition_id=$2 ORDER BY line_no",[f.tenant,r.id]))r.lines~=RequisitionLine(l[0],l[1],l[2],l[3],to!long(l[4]),to!long(l[5]),0);result~=r;}return result;}
 private void record(string tenant,string actor,string action,string id,string number,string correlation){db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,action,"business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);events.append(IntegrationEvent(randomUUID().toString(),tenant,action~".v1",JSONValue(["id":id,"number":number]).toString()));}
 Requisition create(string tenant,Requisition r,string correlation){if(!tenant.length||!r.requester.length||!correlation.length)throw new RequisitionForbidden;db.transaction({
 foreach(l;r.lines)if(db.scopedQuery(tenant,"SELECT id FROM pim_products WHERE tenant=$1 AND id=$2 AND version=$3 AND status='active' FOR SHARE",[tenant,l.product,to!string(l.productVersion)]).length!=1)throw new RequisitionConflict;
 r.number="PR-"~to!string(numbers.next(tenant,"purchase_requisition"));
 db.scopedQuery(tenant,"INSERT INTO purchase_requisitions(tenant,id,number,organization,requester,purpose,created) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,r.id,r.number,r.organization,r.requester,r.purpose,to!string(r.created)]);
 foreach(i,l;r.lines)db.scopedQuery(tenant,"INSERT INTO purchase_requisition_lines(tenant,requisition_id,line_no,product,product_number,product_name,unit,quantity,required_at) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9)",[tenant,r.id,to!string(i+1),l.product,l.number,l.name,l.unit,to!string(l.quantity),to!string(l.requiredAt)]);
 record(tenant,r.requester,"purchase.requisition.created",r.id,r.number,correlation);});return r;}
 void transition(AccessFilter read,AccessFilter write,string id,string target,string reason,long revision,string correlation){validateTransition(target,reason,revision);auto tenant=read.tenant;if(!tenant.length||write.tenant!=tenant||!write.actor.length||!correlation.length)throw new RequisitionForbidden;db.transaction({
 auto rows=db.scopedQuery(tenant,"SELECT organization,number,requester,status,version FROM purchase_requisitions WHERE tenant=$1 AND id=$2 FOR UPDATE",[tenant,id]);if(rows.length!=1)throw new RequisitionForbidden;auto a=rows[0];auto resource=Resource(tenant,a[0],id);if(!read.allows(resource)||!write.allows(resource))throw new RequisitionForbidden;
 if(target=="approved"&&a[2]==write.actor)throw new RequisitionForbidden;
 if(!allowedTransition(a[3],target)||to!long(a[4])!=revision)throw new RequisitionConflict;
 if(db.scopedQuery(tenant,"UPDATE purchase_requisitions SET status=$3,reason=$4,version=version+1 WHERE tenant=$1 AND id=$2 AND version=$5 AND status=$6 RETURNING id",[tenant,id,target,reason,to!string(revision),a[3]]).length!=1)throw new RequisitionConflict;
 record(tenant,write.actor,"purchase.requisition."~target,id,a[1],correlation);});}
}
