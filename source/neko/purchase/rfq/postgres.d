module neko.purchase.rfq.postgres;
import neko.purchase.rfq.model;
import neko.purchase.rfq.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresRfqs : RfqStore {
 private Postgres db; private PostgresNumberRange numbers; private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 Rfq[] list(AccessFilter f,AccessFilter demand){Rfq[] result;if(!f.granted||!demand.granted||!f.tenant.length||f.tenant!=demand.tenant)return result;
 foreach(org;f.organizations)foreach(a;db.scopedQuery(f.tenant,"SELECT id,number,requisition_id,organization,created,deadline FROM purchase_rfqs WHERE tenant=$1 AND organization=$2 ORDER BY created DESC,id LIMIT 100",[f.tenant,org])){
 if(!f.allows(Resource(f.tenant,a[3],a[0]))||!demand.allows(Resource(f.tenant,a[3],a[2])))continue;
 Rfq r;r.id=a[0];r.number=a[1];r.requisitionId=a[2];r.organization=a[3];r.created=to!long(a[4]);r.deadline=to!long(a[5]);
 foreach(s;db.scopedQuery(f.tenant,"SELECT supplier,supplier_name FROM purchase_rfq_suppliers WHERE tenant=$1 AND rfq_id=$2 ORDER BY supplier",[f.tenant,r.id]))r.suppliers~=InvitedSupplier(s[0],s[1],0);result~=r;}return result;}
 Rfq create(AccessFilter f,AccessFilter demand,Rfq r,string correlation){auto tenant=f.tenant;if(!tenant.length||demand.tenant!=tenant||f.actor!=demand.actor||!f.actor.length||!correlation.length)throw new RfqForbidden;
 db.transaction({auto rows=db.scopedQuery(tenant,"SELECT organization,status FROM purchase_requisitions WHERE tenant=$1 AND id=$2 FOR SHARE",[tenant,r.requisitionId]);if(rows.length!=1)throw new RfqForbidden;r.organization=rows[0][0];
 if(!demand.allows(Resource(tenant,r.organization,r.requisitionId))||!f.allows(Resource(tenant,r.organization,r.id)))throw new RfqForbidden;
 if(rows[0][1]!="approved"||r.deadline<=Clock.currTime.toUnixTime())throw new RfqConflict;
 foreach(s;r.suppliers)if(db.scopedQuery(tenant,"SELECT id FROM crm_customers WHERE tenant=$1 AND id=$2 AND version=$3 AND organization=$4 AND status='active' AND partner_role IN ('supplier','both') FOR SHARE",[tenant,s.id,to!string(s.revision),r.organization]).length!=1)throw new RfqConflict;
 r.number="RFQ-"~to!string(numbers.next(tenant,"purchase_rfq"));
 db.scopedQuery(tenant,"INSERT INTO purchase_rfqs(tenant,id,number,requisition_id,organization,created,deadline) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,r.id,r.number,r.requisitionId,r.organization,to!string(r.created),to!string(r.deadline)]);
 foreach(s;r.suppliers)db.scopedQuery(tenant,"INSERT INTO purchase_rfq_suppliers(tenant,rfq_id,supplier,supplier_name) VALUES($1,$2,$3,$4)",[tenant,r.id,s.id,s.name]);
 db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,f.actor,"purchase.rfq.created","business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);
 events.append(IntegrationEvent(randomUUID().toString(),tenant,"purchase.rfq.created.v1",JSONValue(["id":r.id,"number":r.number,"requisitionId":r.requisitionId]).toString()));});return r;}
}
