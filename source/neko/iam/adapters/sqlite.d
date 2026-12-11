module neko.iam.adapters.sqlite;
import neko.iam.application.ports;
import neko.iam.domain.model;
import neko.iam.domain.advanced;
import std.json;
import std.string : toStringz,fromStringz;
import std.exception : enforce;
import std.algorithm : map;
import std.array : array;
import neko.platform.adapters.sqlitebindings;
final class SqliteIdentity : IdentityStore {
 private sqlite3* db;
 this(string path){enforce(sqlite3_open(toStringz(path),&db)==0,"database_open_failed");run("PRAGMA busy_timeout=5000");run("CREATE TABLE IF NOT EXISTS records(kind TEXT NOT NULL, tenant TEXT NOT NULL, id TEXT NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(kind,tenant,id))");}
 private string[] run(string sql,string[] args=[]){sqlite3_stmt* s;enforce(sqlite3_prepare_v2(db,toStringz(sql),-1,&s,null)==0,"database_prepare_failed");scope(exit) sqlite3_finalize(s);foreach(i,a;args)enforce(sqlite3_bind_text(s,cast(int)i+1,toStringz(a),cast(int)a.length,cast(void function(void*) nothrow)-1)==0,"database_bind_failed");string[] rows;int rc;while((rc=sqlite3_step(s))==100){auto p=sqlite3_column_text(s,0);rows~=p is null?"":fromStringz(cast(const(char)*)p).idup;}enforce(rc==101,"database_step_failed");return rows;}
 private JSONValue[] get(string k,string t){return run("SELECT payload FROM records WHERE kind=? AND tenant=? ORDER BY id",[k,t]).map!(x=>parseJSON(x)).array;}
 private void put(string k,string t,string id,JSONValue j){run("INSERT INTO records VALUES(?,?,?,?) ON CONFLICT(kind,tenant,id) DO UPDATE SET payload=excluded.payload",[k,t,id,j.toString]);}
 private static string[] strings(JSONValue j){string[] a;foreach(x;j.array)a~=x.str;return a;}
 Grant[] grants(string t){Grant[] a;foreach(j;get("grant",t))a~=Grant(j["id"].str,j["user"].str,j["role"].str,j["scope"].str,j["organization"].str,j["effect"].str,j["starts"].integer,j["ends"].integer);return a;}
 Relationship[] relationships(string t){Relationship[] a;foreach(j;get("relationship",t))a~=Relationship(j["id"].str,j["user"].str,j["resource"].str,j["kind"].str,j["active"].get!bool);return a;}
 void putGrant(string t,Grant g){put("grant",t,g.id,JSONValue(["id":JSONValue(g.id),"user":JSONValue(g.user),"role":JSONValue(g.role),"scope":JSONValue(g.accessScope),"organization":JSONValue(g.organization),"effect":JSONValue(g.effect),"starts":JSONValue(g.starts),"ends":JSONValue(g.ends)]));}
 void putRelationship(string t,Relationship r){put("relationship",t,r.id,JSONValue(["id":JSONValue(r.id),"user":JSONValue(r.user),"resource":JSONValue(r.resource),"kind":JSONValue(r.kind),"active":JSONValue(r.active)]));}
 Tenant[] tenants(){Tenant[] a;foreach(j;get("tenant",""))a~=Tenant(j["id"].str,j["name"].str,j["active"].get!bool);return a;}
 User[] users(string t){User[] a;foreach(j;get("user",t))a~=User(j["id"].str,strings(j["roles"]),j["hash"].str,j["active"].get!bool,j["organization"].str);return a;}
 Role[] roles(string t){Role[] a;foreach(j;get("role",t))a~=Role(j["id"].str,strings(j["permissions"]), ("scope" in j.object) !is null ? j["scope"].str : "own");return a;}
 Organization[] organizations(string t){Organization[] a;foreach(j;get("org",t))a~=Organization(j["id"].str,j["name"].str,j["parent"].str,j["active"].get!bool);return a;}
 void putTenant(Tenant t){put("tenant","",t.id,JSONValue(["id":JSONValue(t.id),"name":JSONValue(t.name),"active":JSONValue(t.active)]));}
 void putUser(string t,User u){put("user",t,u.id,JSONValue(["id":JSONValue(u.id),"roles":JSONValue(u.roles),"hash":JSONValue(u.hash),"active":JSONValue(u.active),"organization":JSONValue(u.organization)]));}
 void putRole(string t,Role r){put("role",t,r.id,JSONValue(["id":JSONValue(r.id),"permissions":JSONValue(r.permissions),"scope":JSONValue(r.accessScope)]));}
 void putOrganization(string t,Organization o){put("org",t,o.id,JSONValue(["id":JSONValue(o.id),"name":JSONValue(o.name),"parent":JSONValue(o.parent),"active":JSONValue(o.active)]));}
 void provision(Tenant t,User u,Role r){run("BEGIN IMMEDIATE");try{putTenant(t);putRole(t.id,r);putUser(t.id,u);run("COMMIT");}catch(Exception e){run("ROLLBACK");throw e;}}
}
