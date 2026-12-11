module neko.audit.adapters.postgres;
import neko.audit.application.ports;
import neko.audit.domain.model;
import neko.persistence.adapters.postgres;
import std.string : toStringz,fromStringz;
import std.exception : enforce;
import std.conv : to;
final class PostgresAudit : AuditStore {
    private Postgres db;
    this(Postgres db){this.db=db;}
    private AuditEvent[] run(string sql,string[] args=[],bool read=false){
        AuditEvent[] result; foreach(f;db.scopedQuery(args[0],sql,args)) if(read) result~=AuditEvent(f[0],f[1],f[2],f[3],f[4],f[5],to!long(f[6]),to!long(f[7])); return result;
    }
    void append(AuditEvent e) {
        run("INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)",[e.tenant,e.actor,e.action,e.phase,e.outcome,e.correlation,to!string(e.timestamp)]);
    }
    AuditEvent[] list(string tenant,long before,uint limit) {
        return run("SELECT tenant,actor,action,phase,outcome,correlation,ts,seq FROM audit_events WHERE tenant=$1 AND (CAST($2 AS BIGINT)=0 OR seq<CAST($3 AS BIGINT)) ORDER BY seq DESC LIMIT CAST($4 AS INTEGER)",[tenant,to!string(before),to!string(before),to!string(limit)],true);
    }
}
