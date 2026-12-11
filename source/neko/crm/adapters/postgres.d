module neko.crm.adapters.postgres;
import neko.crm.application.ports;
import neko.numberranges.application.ports;
import neko.numberranges.adapters.postgres;
import neko.crm.domain.customer;
import neko.authorization.domain.model;
import neko.persistence.adapters.postgres;
import std.string : toStringz, fromStringz;
import std.exception : enforce;
import std.algorithm : canFind;
import neko.events.application.ports;
import neko.events.domain.model;
import std.json : JSONValue;
import std.uuid : randomUUID;
import std.datetime : Clock;
import std.conv : to;
final class PostgresCustomers : CustomerRepository {
    private Postgres db;
    private EventWriter events;
    private NumberRange numbers;
    this(Postgres db, EventWriter events){this.db=db;this.events=events;this.numbers=new PostgresNumberRange(db);}
    private Customer[] execute(string sql,string[] args=[],bool read=false){
        Customer[] result; foreach(row;db.scopedQuery(args[0],sql,args)) if(read) result~=Customer(row[0],row[1],row[2],row[3],row[4],to!long(row[5]),row[6],row[7]); return result;
    }
    Customer save(string tenant, Customer c, string actor="", string correlation="") {
        enforce(tenant.length && actor.length && correlation.length,"authenticated_write_context_required");
        string number;
        db.transaction({
            number="BP-"~to!string(numbers.next(tenant,"business_partner"));
            execute("INSERT INTO crm_customers(tenant,id,name,organization,partner_kind,partner_role,partner_number) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,c.id,c.name,c.organization,c.kind,c.role,number]);
            events.append(IntegrationEvent(randomUUID().toString(),tenant,"crm.customer.created.v1",JSONValue(["id":c.id,"organization":c.organization,"actor":actor]).toString()));
            db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"crm.customer.created","business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);
        });
        return Customer(c.id,c.name,c.organization,c.kind,c.role,c.revision,number);
    }
    bool update(string tenant, Customer c, string actor, string correlation) {
        enforce(tenant.length && actor.length && correlation.length,"authenticated_write_context_required");
        bool changed;
        db.transaction({
            changed=db.scopedQuery(tenant,"UPDATE crm_customers SET name=$1,partner_kind=$2,partner_role=$3,version=version+1,status=$8 WHERE tenant=$4 AND id=$5 AND organization=$6 AND version=$7 RETURNING version",[c.name,c.kind,c.role,tenant,c.id,c.organization,to!string(c.revision),c.status]).length==1;
            if(changed) db.scopedQuery(tenant,"INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[tenant,actor,"crm.customer.updated","business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);
        });
        return changed;
    }
    Customer[] list(AccessFilter filter) {
        Customer[] result;
        if(!filter.granted || !filter.tenant.length) return result;
        // Per-organization bound query avoids SQLite parameter count limits.
        string[] seen;
        foreach(org;filter.organizations) if(!filter.deniedOrganizations.canFind(org))
            foreach(c;execute("SELECT id,name,organization,partner_kind,partner_role,version,partner_number,status FROM crm_customers WHERE tenant=$1 AND organization=$2 ORDER BY id",[filter.tenant,org],true))
                if(filter.allows(Resource(filter.tenant,c.organization,c.id)) && !seen.canFind(c.id)){result~=c;seen~=c.id;}
        foreach(id;filter.relatedIds) if(!seen.canFind(id) && !filter.deniedIds.canFind(id))
            foreach(c;execute("SELECT id,name,organization,partner_kind,partner_role,version,partner_number,status FROM crm_customers WHERE tenant=$1 AND id=$2",[filter.tenant,id],true))
                if(filter.allows(Resource(filter.tenant,c.organization,c.id))){result~=c;seen~=c.id;}
        return result;
    }
}
