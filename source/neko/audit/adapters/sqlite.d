module neko.audit.adapters.sqlite;
import neko.audit.application.ports;
import neko.audit.domain.model;
import neko.platform.adapters.sqlitebindings;
import std.string : toStringz,fromStringz;
import std.exception : enforce;
import std.conv : to;
final class SqliteAudit : AuditStore {
    private sqlite3* db;
    this(string path) {
        enforce(sqlite3_open(toStringz(path),&db)==0,"audit_open_failed");
        run("PRAGMA busy_timeout=5000");
        run("CREATE TABLE IF NOT EXISTS audit_events (seq INTEGER PRIMARY KEY AUTOINCREMENT, tenant TEXT NOT NULL, actor TEXT NOT NULL, action TEXT NOT NULL, phase TEXT NOT NULL, outcome TEXT NOT NULL, correlation TEXT NOT NULL, ts INTEGER NOT NULL)");
        run("CREATE INDEX IF NOT EXISTS audit_tenant_seq ON audit_events(tenant,seq DESC)");
        run("CREATE TRIGGER IF NOT EXISTS audit_no_update BEFORE UPDATE ON audit_events BEGIN SELECT RAISE(ABORT,'append_only'); END");
        run("CREATE TRIGGER IF NOT EXISTS audit_no_delete BEFORE DELETE ON audit_events BEGIN SELECT RAISE(ABORT,'append_only'); END");
    }
    private AuditEvent[] run(string sql,string[] args=[],bool read=false) {
        sqlite3_stmt* s;
        enforce(sqlite3_prepare_v2(db,toStringz(sql),-1,&s,null)==0,"audit_prepare_failed");
        scope(exit) sqlite3_finalize(s);
        foreach(i,a;args) enforce(sqlite3_bind_text(s,cast(int)i+1,toStringz(a),cast(int)a.length,cast(void function(void*) nothrow)-1)==0,"audit_bind_failed");
        AuditEvent[] result; int rc;
        while((rc=sqlite3_step(s))==100) if(read) {
            string[8] f;
            foreach(i;0..8) f[i]=fromStringz(cast(const(char)*)sqlite3_column_text(s,i)).idup;
            result~=AuditEvent(f[0],f[1],f[2],f[3],f[4],f[5],to!long(f[6]),to!long(f[7]));
        }
        enforce(rc==101,"audit_step_failed");return result;
    }
    void append(AuditEvent e) {
        run("INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES(?,?,?,?,?,?,?)",[e.tenant,e.actor,e.action,e.phase,e.outcome,e.correlation,to!string(e.timestamp)]);
    }
    AuditEvent[] list(string tenant,long before,uint limit) {
        return run("SELECT tenant,actor,action,phase,outcome,correlation,ts,seq FROM audit_events WHERE tenant=? AND (?='0' OR seq<CAST(? AS INTEGER)) ORDER BY seq DESC LIMIT CAST(? AS INTEGER)",[tenant,to!string(before),to!string(before),to!string(limit)],true);
    }
}
