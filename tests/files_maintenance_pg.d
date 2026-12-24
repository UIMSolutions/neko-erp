/* File purge, rescan and orphan sweep against PostgreSQL; disposable migrated database only.
   ldc2 -i -Isource -of=/tmp/files_maintenance tests/files_maintenance_pg.d -L-lpq -L-lsodium
   NEKO_DISPOSABLE_TEST_DB=1 NEKO_PG_DSN=... NEKO_FILES_ROOT=<empty directory> /tmp/files_maintenance */
import neko.files.model, neko.files.ports, neko.files.service, neko.files.filesystem, neko.files.postgres;
import neko.authorization.application.ports, neko.authorization.domain.model;
import neko.persistence.adapters.postgres, neko.platform.moduleaccess, neko.iam.adapters.crypto;
import neko.crm.adapters.memory : UuidGenerator;
import std.process : environment;
import std.exception : enforce, assertThrown;
import std.stdio : writeln;
import std.conv : to;
import std.uuid : randomUUID;
void check(bool ok,string what,size_t line=__LINE__){enforce(ok,what);}
final class All : AuthorizationPort {
    string tenant; this(string t){tenant=t;}
    AccessFilter filter(string token,string permission){AccessFilter f;f.tenant=tenant;f.permission=permission;f.granted=true;f.actor="tester";f.organizations=[""];return f;}
}
final class Scanner : MalwareScanner { string result="failed"; string scan(void delegate(ByteSink) c){size_t n;c((const(ubyte)[] d){n+=d.length;});return n?result:"failed";} }
void main() {
    enforce(environment.get("NEKO_DISPOSABLE_TEST_DB")=="1");
    auto db=new Postgres(environment["NEKO_PG_DSN"],2); scope(exit) db.close();
    auto tenant="maint-"~randomUUID().toString()[0..8], customer=randomUUID().toString();
    db.scopedQuery(tenant,"INSERT INTO crm_customers(tenant,id,name,organization,partner_number) VALUES($1,$2,'M','','M-1')",[tenant,customer]);
    long now=1_770_000_000;
    auto store=new PostgresFiles(db); auto content=new FilesystemContent(environment["NEKO_FILES_ROOT"]); auto scanner=new Scanner;
    auto svc=new FileService(store,content,scanner,new All(tenant),new AlwaysEnabled,new UuidGenerator,new ArgonCredentials,FileSettings.init,()=>now);
    StoredFile up(){auto rest=cast(const(ubyte)[])"hello";return svc.upload("k","crm.partner",customer,"a.txt",5,(ubyte[] b){auto n=rest.length;b[0..n]=rest[];rest=null;return n;},"c");}
    auto a=up(), b=up();
    check(store.find(tenant,a.id).scan=="failed","blocked");
    scanner.result="clean"; svc.maintain(tenant);
    check(store.find(tenant,a.id).scan=="clean" && store.find(tenant,a.id).revision==2,"rescan");
    svc.setDeleted("k",a.id,2,true,"c"); svc.setDeleted("k",b.id,2,true,"c"); svc.setHold("k",b.id,3,true,"c");
    svc.maintain(tenant); check(store.find(tenant,a.id).id.length!=0,"too early");
    now+=31*86400; svc.maintain(tenant);
    check(!store.find(tenant,a.id).id.length && content.size(a.key)==-1,"purged");
    check(store.find(tenant,b.id).status=="deleted" && content.size(b.key)==5,"hold survives");
    // Order files: outside the window nothing is deletable; a correction is purged despite retention.
    auto order=randomUUID().toString();
    db.scopedQuery(tenant,"INSERT INTO sales_orders(tenant,id,number,organization,customer,customer_name,currency,created,total_minor) VALUES($1,$2,'SO-1','',$3,'M','EUR',$4,0)",[tenant,order,customer,to!string(now)]);
    StoredFile attach(){auto rest=cast(const(ubyte)[])"hello";return svc.upload("k","sales.order",order,"a.txt",5,(ubyte[] x){auto n=rest.length;x[0..n]=rest[];rest=null;return n;},"c");}
    auto kept=attach(), wrong=attach();
    svc.setDeleted("k",wrong.id,1,true,"c","wrong order");
    check(store.find(tenant,wrong.id).correction=="wrong order","reason stored");
    now+=86400; assertThrown!FileConflict(svc.setDeleted("k",kept.id,1,true,"c","too late"));
    now+=31*86400; svc.maintain(tenant);
    check(!store.find(tenant,wrong.id).id.length && content.size(wrong.key)==-1 && store.find(tenant,kept.id).status=="active","correction purge");
    // The database guard refuses shortcuts around the lifecycle.
    assertThrown(db.scopedQuery(tenant,"DELETE FROM neko_files WHERE tenant=$1",[tenant]));
    assertThrown(db.scopedQuery(tenant,"UPDATE neko_files SET status='purging',version=version+1 WHERE tenant=$1",[tenant]));
    check(!store.find("other",b.id).id.length && !store.knownKey("other",b.key),"tenant isolation");
    // Orphans are moved, known content stays.
    auto s=content.stage((ubyte[] x){static bool done;if(done)return size_t(0);done=true;x[0]='x';return size_t(1);},9);
    content.commit(s,tenant~"/zz/orphan");
    now=long.max/2; svc.sweep(tenant);
    check(content.size(tenant~"/zz/orphan")==-1 && content.size(b.key)==5,"sweep");
    writeln("files maintenance: rescan, purge, hold, correction, guard, isolation and sweep passed");
}
