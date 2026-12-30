// SPDX-License-Identifier: Apache-2.0
module neko.education.postgres;
import neko.education.service;
import neko.persistence.adapters.postgres : Postgres;

final class PostgresEducation : EducationStore {
    private Postgres db;
    this(Postgres db) { this.db = db; }

    Record[] list(string tenant) {
        Record[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT organization,person_ref,qualification,certificate,
                to_char(starts,'YYYY-MM-DD'),to_char(ends,'YYYY-MM-DD')
            FROM education_records WHERE tenant=$1 ORDER BY ends,organization,person_ref,certificate`, [tenant]))
            rows ~= Record(r[0],r[1],r[2],r[3],r[4],r[5]);
        return rows;
    }

    bool insert(string tenant, Record r) {
        return db.scopedQuery(tenant, `INSERT INTO education_records
            (tenant,organization,person_ref,qualification,certificate,starts,ends)
            VALUES($1,$2,$3,$4,$5,$6::date,$7::date) ON CONFLICT DO NOTHING RETURNING certificate`,
            [tenant,r.organization,r.person,r.qualification,r.certificate,r.starts,r.ends]).length == 1;
    }
}
