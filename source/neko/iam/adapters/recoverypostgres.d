module neko.iam.adapters.recoverypostgres;
import neko.iam.application.recovery;
import neko.persistence.adapters.postgres;
import std.exception : enforce;
import std.datetime.systime : Clock;
import std.conv : to;

final class PostgresSystemAdminRecovery : SystemAdminRecoveryStore {
    private Postgres db;
    this(Postgres db) { this.db = db; }
    void replaceSystemAdminHash(string hash, string correlation) {
        db.transaction({
            auto tenants = db.scopedQuery("@catalog", "SELECT id FROM records WHERE kind='tenant' AND tenant='' AND id='system' AND payload::jsonb->>'active'='true' FOR UPDATE");
            enforce(tenants.length == 1, "system_tenant_not_active");
            auto changed = db.scopedQuery("system", "UPDATE records SET payload=jsonb_set(payload::jsonb,'{hash}',to_jsonb($1::text),false)::text WHERE kind='user' AND tenant='system' AND id='admin' AND payload::jsonb->>'active'='true' AND (payload::jsonb->'roles') ? 'admin' AND jsonb_typeof(payload::jsonb->'hash')='string' RETURNING id", [hash]);
            enforce(changed.length == 1, "system_admin_not_active");
            db.scopedQuery("system", "INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES($1,$2,$3,$4,$5,$6,$7)", ["system","local-maintenance","iam.system_admin.recovered","business","committed",correlation,to!string(Clock.currTime.toUnixTime())]);
        });
    }
}
