module neko.crm.finance.postgres;
import neko.crm.finance.model;
import neko.crm.finance.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
import std.datetime : Clock;
import std.exception : enforce;
final class PostgresFinance : FinanceStore {
    private Postgres db;
    this(Postgres db){this.db=db;}
    FinancialDetail[] list(string tenant,string partner,string organization,string kind){
        FinancialDetail[] result;
        foreach(r;db.scopedQuery(tenant,"SELECT d.id,d.partner,d.kind,d.label,d.value,d.bic,d.net_days,d.discount_days,d.discount_bps,d.version FROM crm_partner_finance d JOIN crm_customers c ON c.tenant=d.tenant AND c.id=d.partner WHERE d.tenant=$1 AND d.partner=$2 AND c.organization=$3 AND d.kind=$4 ORDER BY d.id",[tenant,partner,organization,kind])) result~=FinancialDetail(r[0],r[1],r[2],r[3],r[4],r[5],to!long(r[6]),to!long(r[7]),to!long(r[8]),to!long(r[9]));
        return result;
    }
    bool save(string tenant,string organization,FinancialDetail d,string actor,string correlation){
        enforce(actor.length&&correlation.length,"authenticated_write_context_required");
        auto args=[tenant,d.partner,d.id,d.kind,d.label,d.value,d.bic,to!string(d.netDays),to!string(d.discountDays),to!string(d.discountBps),organization];
        bool changed;
        db.transaction({
            if(!d.revision) changed=db.scopedQuery(tenant,"INSERT INTO crm_partner_finance(tenant,partner,id,kind,label,value,bic,net_days,discount_days,discount_bps) SELECT $1,$2,$3,$4,$5,$6,$7,CAST($8 AS BIGINT),CAST($9 AS BIGINT),CAST($10 AS BIGINT) FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$11 ON CONFLICT(tenant,partner,id) DO NOTHING RETURNING version",args).length==1;
            else changed=db.scopedQuery(tenant,"UPDATE crm_partner_finance SET label=$5,value=$6,bic=$7,net_days=CAST($8 AS BIGINT),discount_days=CAST($9 AS BIGINT),discount_bps=CAST($10 AS BIGINT),version=version+1 WHERE tenant=$1 AND partner=$2 AND id=$3 AND kind=$4 AND version=$12 AND EXISTS(SELECT 1 FROM crm_customers WHERE tenant=$1 AND id=$2 AND organization=$11) RETURNING version",args~to!string(d.revision)).length==1;
            if(changed) db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"crm.finance."~d.kind~(d.revision?".updated":".created"),"business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);
        });
        return changed;
    }
}
