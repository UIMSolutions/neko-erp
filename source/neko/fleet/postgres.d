// SPDX-License-Identifier: Apache-2.0
module neko.fleet.postgres;

import neko.fleet.service;
import neko.persistence.adapters.postgres : Postgres;

final class PostgresFleet : FleetStore {
    private Postgres db;
    this(Postgres db) { this.db = db; }

    Vehicle[] vehicles(string tenant, string id) {
        Vehicle[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT id,organization,fleet_number,model,plate
            FROM fleet_vehicles WHERE tenant=$1 AND ($2='' OR id=$2) ORDER BY fleet_number`, [tenant,id]))
            rows ~= Vehicle(r[0],r[1],r[2],r[3],r[4]);
        return rows;
    }

    bool create(string tenant, Vehicle v) {
        return db.scopedQuery(tenant, `INSERT INTO fleet_vehicles(tenant,id,organization,fleet_number,model,plate)
            VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT DO NOTHING RETURNING id`,
            [tenant,v.id,v.organization,v.number,v.model,v.plate]).length == 1;
    }

    Assignment[] overlaps(string tenant, string vehicle, string starts, string ends) {
        Assignment[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT a.id,a.destination,to_char(a.starts,'YYYY-MM-DD'),to_char(a.ends,'YYYY-MM-DD')
            FROM fleet_assignments a JOIN fleet_vehicles v USING(tenant,slot)
            WHERE v.tenant=$1 AND v.id=$2 AND NOT a.cancelled
              AND a.starts <= $4::date AND a.ends >= $3::date ORDER BY a.starts`, [tenant,vehicle,starts,ends]))
            rows ~= Assignment(r[0],r[1],r[2],r[3]);
        return rows;
    }

    bool reserve(string tenant, string vehicle, Assignment a) {
        return db.scopedQuery(tenant, `INSERT INTO fleet_assignments(tenant,id,slot,destination,starts,ends)
            SELECT tenant,$3,slot,$4,$5::date,$6::date FROM fleet_vehicles WHERE tenant=$1 AND id=$2
            ON CONFLICT DO NOTHING RETURNING id`, [tenant,vehicle,a.id,a.destination,a.starts,a.ends]).length == 1;
    }

    bool cancel(string tenant, string vehicle, string id, string destination) {
        return db.scopedQuery(tenant, `UPDATE fleet_assignments a SET cancelled=true
            FROM fleet_vehicles v WHERE v.tenant=$1 AND v.id=$2 AND a.tenant=v.tenant AND a.slot=v.slot
              AND a.id=$3 AND a.destination=$4 AND NOT a.cancelled RETURNING a.id`,
            [tenant,vehicle,id,destination]).length == 1;
    }

    ServiceEntry[] entries(string tenant, string vehicle) {
        ServiceEntry[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT id,kind,reference,to_char(starts,'YYYY-MM-DD'),
            to_char(ends,'YYYY-MM-DD'),outcome,coalesce(to_char(completed,'YYYY-MM-DD'),'')
            FROM fleet_service WHERE tenant=$1 AND vehicle=$2 ORDER BY completed IS NOT NULL,ends,id`,
            [tenant,vehicle]))
            rows ~= ServiceEntry(r[0],r[1],r[2],r[3],r[4],r[5],r[6]);
        return rows;
    }

    bool addEntry(string tenant, string vehicle, ServiceEntry entry) {
        return db.scopedQuery(tenant, `INSERT INTO fleet_service(tenant,vehicle,id,kind,reference,starts,ends)
            VALUES($1,$2,$3,$4,$5,$6::date,$7::date) ON CONFLICT DO NOTHING RETURNING id`,
            [tenant,vehicle,entry.id,entry.kind,entry.reference,entry.starts,entry.ends]).length == 1;
    }

    bool finish(string tenant, string vehicle, string id, string outcome, string today) {
        return db.scopedQuery(tenant, `UPDATE fleet_service SET outcome=$4,completed=$5::date
            WHERE tenant=$1 AND vehicle=$2 AND id=$3 AND completed IS NULL AND
            ((kind='inspection' AND $4 IN ('passed','failed')) OR (kind='maintenance' AND $4='done'))
            RETURNING id`, [tenant,vehicle,id,outcome,today]).length == 1;
    }
}
