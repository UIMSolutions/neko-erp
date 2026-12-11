// Actual production migration runner, against a randomly named disposable database.
import neko.persistence.adapters.postgres;
import std.process : environment;
import std.string : startsWith;
import std.exception : enforce;
void main(string[] args) {
    enforce(environment.get("NEKO_DISPOSABLE_TEST_DB", "") == "1", "disposable database required");
    auto name = environment.get("PGDATABASE", "");
    enforce(name.startsWith("neko_inv_upgrade_"), "unexpected database name");
    enforce(args.length == 2 && (args[1] == "valid" || args[1] == "invalid"), "expected valid or invalid");
    auto db = new Postgres("dbname=" ~ name ~ " connect_timeout=5", 2);
    scope(exit) db.close();
    enforce(db.query("SELECT current_database()")[0][0] == name, "unexpected database");
    enforce(db.query("SELECT max(version) FROM neko_schema_migrations")[0][0] == "38", "expected schema 38");
    bool rejected;
    try { db.migrate(); }
    catch(Exception e) {
        if(args[1] != "invalid" || e.msg != "postgres_query_failed") throw e;
        rejected = true;
    }
    enforce(rejected == (args[1] == "invalid"), "unexpected migration outcome");
    if(rejected) {
        enforce(db.query("SELECT max(version) FROM neko_schema_migrations")[0][0] == "38", "history rollback failed");
        enforce(db.query("SELECT (to_regclass('public.inventory_balance_guard') IS NULL)::text")[0][0] == "true", "schema rollback failed");
    } else {
        db.checkSchema();
        db.migrate(); // Repeat must be a no-op.
        db.checkSchema();
        enforce(db.query("SELECT quantity FROM inventory_balance_guard")[0][0] == "6", "backfill mismatch");
    }
    enforce(db.query("SELECT count(*) FROM inventory_movements")[0][0] == "2", "journal changed");
}
