// Standalone integration test against a disposable PostgreSQL database.
import neko.persistence.adapters.postgres;
import std.process : environment;
import std.exception : assertThrown;
import core.thread : Fiber;
void main() {
    auto db = new Postgres(environment.get("NEKO_PG_DSN", ""), 2);
    scope(exit) db.close();
    // Deliberately interleave fibers to exercise lease isolation; application callbacks must not yield.
    string aPid, bPid;
    auto a = new Fiber({ db.transaction({
        aPid=db.query("SELECT pg_backend_pid()")[0][0];
        db.query("SELECT set_config('neko.tenant_id','a',true)");
        Fiber.yield();
        assert(db.query("SELECT current_setting('neko.tenant_id')")[0][0]=="a");
        assert(db.query("SELECT pg_backend_pid()")[0][0]==aPid);
    }); });
    auto b = new Fiber({ db.transaction({
        bPid=db.query("SELECT pg_backend_pid()")[0][0];
        db.query("SELECT set_config('neko.tenant_id','b',true)");
        Fiber.yield();
        assert(db.query("SELECT current_setting('neko.tenant_id')")[0][0]=="b");
    }); });
    a.call(); b.call();
    assert(aPid!=bPid);
    assertThrown!Exception(db.query("SELECT 1"));
    a.call(); b.call();
    assert(db.query("SELECT coalesce(current_setting('neko.tenant_id',true),'')")[0][0]=="");
    assertThrown!Exception(db.transaction({
        try { db.query("SELECT 1/0"); } catch(Exception) {}
    }));
    assert(db.query("SELECT 1")[0][0]=="1");
    assertThrown!Exception(db.transaction({db.transaction({});}));
    assert(db.query("SELECT 1")[0][0]=="1");
}
