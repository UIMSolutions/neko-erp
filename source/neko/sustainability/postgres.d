// SPDX-License-Identifier: Apache-2.0
module neko.sustainability.postgres;
import neko.sustainability.service;
import neko.persistence.adapters.postgres : Postgres;

final class PostgresConsumption : ConsumptionStore {
    private Postgres db;
    this(Postgres db) { this.db = db; }

    Record[] list(string tenant) {
        Record[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT organization,to_char(period,'YYYY-MM'),metric,meter,amount::text,
                sum(amount) OVER (PARTITION BY tenant,organization,period,metric)::text
            FROM consumption_records WHERE tenant=$1 ORDER BY period DESC,organization,metric,meter`, [tenant]))
            rows ~= Record(r[0],r[1],r[2],r[3],r[4],r[5]);
        return rows;
    }

    bool insert(string tenant, Record r) {
        return db.scopedQuery(tenant, `INSERT INTO consumption_records
            (tenant,organization,period,metric,meter,amount)
            VALUES($1,$2,$3::date,$4,$5,$6::numeric) ON CONFLICT DO NOTHING RETURNING meter`,
            [tenant,r.organization,r.period ~ "-01",r.metric,r.meter,r.amount]).length == 1;
    }
}
