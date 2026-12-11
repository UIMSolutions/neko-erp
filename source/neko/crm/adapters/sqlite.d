module neko.crm.adapters.sqlite;
import neko.crm.application.ports;
import neko.crm.domain.customer;
import neko.authorization.domain.model;
import neko.platform.adapters.sqlitebindings : sqlite3, sqlite3_stmt, sqlite3_open, sqlite3_prepare_v2, sqlite3_bind_text, sqlite3_step, sqlite3_finalize, sqlite3_column_text;
import std.string : toStringz, fromStringz;
import std.exception : enforce;
import std.conv : to;
import std.algorithm : canFind;
final class SqliteCustomers : CustomerRepository {
    private sqlite3* db;
    this(string path) {
        enforce(sqlite3_open(toStringz(path), &db)==0,"database_open_failed");
        execute("PRAGMA busy_timeout=5000");
        execute("CREATE TABLE IF NOT EXISTS crm_customers (tenant TEXT NOT NULL, id TEXT NOT NULL, name TEXT NOT NULL, organization TEXT NOT NULL, PRIMARY KEY(tenant,id))");
        execute("BEGIN IMMEDIATE");
        try {
            ensureColumn("partner_kind", "ALTER TABLE crm_customers ADD COLUMN partner_kind TEXT NOT NULL DEFAULT 'organization' CHECK(partner_kind IN ('person','organization'))");
            ensureColumn("partner_role", "ALTER TABLE crm_customers ADD COLUMN partner_role TEXT NOT NULL DEFAULT 'customer' CHECK(partner_role IN ('customer','supplier','both','prospect'))");
            ensureColumn("version", "ALTER TABLE crm_customers ADD COLUMN version INTEGER NOT NULL DEFAULT 1 CHECK(version>0)");
            ensureColumn("status", "ALTER TABLE crm_customers ADD COLUMN status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive','archived'))");
            execute("COMMIT");
        } catch(Exception e) { execute("ROLLBACK"); throw e; }
        execute("CREATE INDEX IF NOT EXISTS crm_scope_idx ON crm_customers(tenant,organization,id)");
    }
    private void ensureColumn(string name, string ddl) {
        sqlite3_stmt* stmt;
        enforce(sqlite3_prepare_v2(db,toStringz("PRAGMA table_info(crm_customers)"),-1,&stmt,null)==0,"schema_read_failed");
        bool found; int rc;
        { scope(exit) sqlite3_finalize(stmt);
          while((rc=sqlite3_step(stmt))==100) if(fromStringz(cast(const(char)*)sqlite3_column_text(stmt,1))==name) found=true;
          enforce(rc==101,"schema_read_failed"); }
        if(!found) execute(ddl);
    }
    private Customer[] execute(string sql, string[] args=[], bool read=false) {
        sqlite3_stmt* stmt;
        enforce(sqlite3_prepare_v2(db,toStringz(sql),-1,&stmt,null)==0,"database_prepare_failed");
        scope(exit) sqlite3_finalize(stmt);
        foreach(i,a;args) enforce(sqlite3_bind_text(stmt,cast(int)i+1,toStringz(a),cast(int)a.length,cast(void function(void*) nothrow)-1)==0,"database_bind_failed");
        Customer[] result; int rc;
        while((rc=sqlite3_step(stmt))==100) if(read) {
            string[7] fields;
            foreach(i;0..7) fields[i]=fromStringz(cast(const(char)*)sqlite3_column_text(stmt,i)).idup;
            result~=Customer(fields[0],fields[1],fields[2],fields[3],fields[4],to!long(fields[5]),"",fields[6]);
        }
        enforce(rc==101,"database_step_failed"); return result;
    }
    Customer save(string tenant, Customer c, string actor="", string correlation="") {
        enforce(tenant.length!=0,"tenant_required");
        execute("INSERT INTO crm_customers(tenant,id,name,organization,partner_kind,partner_role) VALUES(?,?,?,?,?,?)",[tenant,c.id,c.name,c.organization,c.kind,c.role]);
        return c;
    }
    bool update(string tenant, Customer c, string actor, string correlation) {
        return execute("UPDATE crm_customers SET name=?,partner_kind=?,partner_role=?,version=version+1,status=? WHERE tenant=? AND id=? AND organization=? AND version=? RETURNING id,name,organization,partner_kind,partner_role,version,status",[c.name,c.kind,c.role,c.status,tenant,c.id,c.organization,to!string(c.revision)],true).length==1;
    }
    Customer[] list(AccessFilter filter) {
        Customer[] result;
        if(!filter.granted || !filter.tenant.length) return result;
        // Per-organization bound query avoids SQLite parameter count limits.
        string[] seen;
        foreach(org;filter.organizations) if(!filter.deniedOrganizations.canFind(org))
            foreach(c;execute("SELECT id,name,organization,partner_kind,partner_role,version,status FROM crm_customers WHERE tenant=? AND organization=? ORDER BY id",[filter.tenant,org],true))
                if(filter.allows(Resource(filter.tenant,c.organization,c.id)) && !seen.canFind(c.id)){result~=c;seen~=c.id;}
        foreach(id;filter.relatedIds) if(!seen.canFind(id) && !filter.deniedIds.canFind(id))
            foreach(c;execute("SELECT id,name,organization,partner_kind,partner_role,version,status FROM crm_customers WHERE tenant=? AND id=?",[filter.tenant,id],true))
                if(filter.allows(Resource(filter.tenant,c.organization,c.id))){result~=c;seen~=c.id;}
        return result;
    }
}
