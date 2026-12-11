module neko.purchase.supplierquotes.postgres;
import neko.purchase.supplierquotes.model;
import neko.purchase.supplierquotes.ports;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import neko.numberranges.adapters.postgres;
import neko.events.application.ports;
import neko.events.domain.model;
import std.conv : to;
import std.datetime : Clock;
import std.uuid : randomUUID;
import std.json : JSONValue;
final class PostgresSupplierQuotes : SupplierQuoteStore {
 private Postgres db;private PostgresNumberRange numbers;private EventWriter events;
 this(Postgres d,EventWriter e){db=d;numbers=new PostgresNumberRange(d);events=e;}
 private void scopeCheck(AccessFilter f,AccessFilter rfq,AccessFilter demand,string org,string id,string requisition){if(f.tenant!=rfq.tenant||f.tenant!=demand.tenant||f.actor!=rfq.actor||f.actor!=demand.actor||!rfq.allows(Resource(f.tenant,org,id))||!demand.allows(Resource(f.tenant,org,requisition)))throw new SupplierQuoteForbidden;}
 SupplierQuote[] list(AccessFilter f,AccessFilter rfq,AccessFilter demand,string rfqId){SupplierQuote[] result;auto t=f.tenant;auto parent=db.scopedQuery(t,"SELECT organization,requisition_id FROM purchase_rfqs WHERE tenant=$1 AND id=$2",[t,rfqId]);if(parent.length!=1)throw new SupplierQuoteForbidden;auto org=parent[0][0];scopeCheck(f,rfq,demand,org,rfqId,parent[0][1]);
 foreach(a;db.scopedQuery(t,"SELECT id,number,supplier,supplier_name,currency,created,valid_until FROM purchase_supplier_quotes WHERE tenant=$1 AND rfq_id=$2 ORDER BY currency,total_minor,id",[t,rfqId])){if(!f.allows(Resource(t,org,a[0])))continue;SupplierQuote q;q.id=a[0];q.number=a[1];q.rfqId=rfqId;q.supplier=a[2];q.supplierName=a[3];q.currency=a[4];q.created=to!long(a[5]);q.validUntil=to!long(a[6]);foreach(l;db.scopedQuery(t,"SELECT line_no,quantity,amount_minor,lead_days FROM purchase_supplier_quote_lines WHERE tenant=$1 AND quote_id=$2 ORDER BY line_no",[t,q.id]))q.lines~=SupplierQuoteLine(to!long(l[0]),to!long(l[1]),to!long(l[2]),to!long(l[3]));result~=q;}return result;}
 SupplierQuote create(AccessFilter f,AccessFilter rfq,AccessFilter demand,SupplierQuote q,string correlation){auto t=f.tenant;q.validate();db.transaction({auto parent=db.scopedQuery(t,"SELECT r.organization,r.requisition_id,r.deadline,d.status FROM purchase_rfqs r JOIN purchase_requisitions d ON d.tenant=r.tenant AND d.id=r.requisition_id WHERE r.tenant=$1 AND r.id=$2 FOR SHARE OF r,d",[t,q.rfqId]);if(parent.length!=1)throw new SupplierQuoteForbidden;auto org=parent[0][0],req=parent[0][1];scopeCheck(f,rfq,demand,org,q.rfqId,req);if(!f.allows(Resource(t,org,q.id)))throw new SupplierQuoteForbidden;auto now=Clock.currTime.toUnixTime();if(parent[0][3]!="approved"||now>=to!long(parent[0][2])||now>=q.validUntil)throw new SupplierQuoteConflict;
 auto ss=db.scopedQuery(t,"SELECT s.supplier_name FROM purchase_rfq_suppliers s JOIN crm_customers c ON c.tenant=s.tenant AND c.id=s.supplier WHERE s.tenant=$1 AND s.rfq_id=$2 AND s.supplier=$3 AND c.status='active' AND c.partner_role IN ('supplier','both') AND c.organization=$4 FOR SHARE OF c",[t,q.rfqId,q.supplier,org]);if(ss.length!=1)throw new SupplierQuoteConflict;q.supplierName=ss[0][0];
 auto lines=db.scopedQuery(t,"SELECT line_no,quantity FROM purchase_requisition_lines WHERE tenant=$1 AND requisition_id=$2",[t,req]);if(lines.length!=q.lines.length)throw new InvalidSupplierQuote;foreach(l;q.lines){bool found;foreach(r;lines)if(l.lineNo==to!long(r[0])&&l.quantity==to!long(r[1]))found=true;if(!found)throw new InvalidSupplierQuote;}
 q.number="SQ-"~to!string(numbers.next(t,"purchase_supplier_quote"));db.scopedQuery(t,"INSERT INTO purchase_supplier_quotes(tenant,id,number,rfq_id,requisition_id,supplier,supplier_name,currency,created,valid_until,total_minor) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)",[t,q.id,q.number,q.rfqId,req,q.supplier,q.supplierName,q.currency,to!string(q.created),to!string(q.validUntil),to!string(q.total())]);foreach(l;q.lines)db.scopedQuery(t,"INSERT INTO purchase_supplier_quote_lines(tenant,quote_id,requisition_id,line_no,quantity,amount_minor,lead_days) VALUES($1,$2,$3,$4,$5,$6,$7)",[t,q.id,req,to!string(l.lineNo),to!string(l.quantity),to!string(l.amountMinor),to!string(l.leadDays)]);
 db.scopedQuery(t,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[t,f.actor,"purchase.supplierquote.created","business","committed",correlation,to!string(now)]);events.append(IntegrationEvent(randomUUID().toString(),t,"purchase.supplierquote.created.v1",JSONValue(["id":q.id,"number":q.number,"rfqId":q.rfqId]).toString()));});return q;}
}
