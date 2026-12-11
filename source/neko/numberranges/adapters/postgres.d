module neko.numberranges.adapters.postgres;
import neko.numberranges.application.ports;
import neko.persistence.adapters.postgres;
import std.conv : to;
import std.exception : enforce;
final class PostgresNumberRange : NumberRange {
    private Postgres db;
    this(Postgres db) { this.db=db; }
    long next(string tenant, string key) {
        enforce(db.hasTransaction && tenant.length && key.length && key.length<=64,"number_range_context_required");
        auto rows=db.scopedQuery(tenant,"INSERT INTO neko_number_ranges(tenant,range_key,last_value) VALUES($1,$2,1) ON CONFLICT(tenant,range_key) DO UPDATE SET last_value=neko_number_ranges.last_value+1 RETURNING last_value",[tenant,key]);
        enforce(rows.length==1,"number_range_allocation_failed");
        return to!long(rows[0][0]);
    }
}
