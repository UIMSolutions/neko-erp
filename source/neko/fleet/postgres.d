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

    Meter[] meters(string tenant, string vehicle) {
        Meter[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT unit,reading,
            to_char(recorded AT TIME ZONE 'UTC','YYYY-MM-DD HH24:MI:SS')
            FROM fleet_meters WHERE tenant=$1 AND vehicle=$2 ORDER BY unit`, [tenant,vehicle]))
            rows ~= Meter(r[0],r[1],r[2]);
        return rows;
    }

    bool record(string tenant, string vehicle, Meter meter) {
        return db.scopedQuery(tenant, `WITH changed AS (
            INSERT INTO fleet_meters(tenant,vehicle,unit,reading) VALUES($1,$2,$3,$4::bigint)
            ON CONFLICT(tenant,vehicle,unit) DO UPDATE SET reading=excluded.reading, recorded=clock_timestamp()
            WHERE fleet_meters.reading<excluded.reading RETURNING tenant,vehicle,unit,reading,recorded)
            INSERT INTO fleet_meter_log(tenant,vehicle,unit,reading,recorded)
            SELECT tenant,vehicle,unit,reading,recorded FROM changed RETURNING unit`,
            [tenant,vehicle,meter.unit,meter.value]).length == 1;
    }

    ServiceEntry[] entries(string tenant, string vehicle) {
        import std.json : parseJSON;
        ServiceEntry[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT id,kind,reference,to_char(starts,'YYYY-MM-DD'),
            to_char(ends,'YYYY-MM-DD'),outcome,coalesce(to_char(completed,'YYYY-MM-DD'),''),
            meter_unit,coalesce(nullif(meter_step,0)::text,''),coalesce(nullif(meter_limit,0)::text,''),
            checklist,results FROM fleet_service WHERE tenant=$1 AND vehicle=$2
            ORDER BY completed IS NOT NULL,ends,id`, [tenant,vehicle])) {
            auto entry = ServiceEntry(r[0],r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]);
            foreach (label; parseJSON(r[10]).array) entry.checklist ~= label.str;
            foreach (result; parseJSON(r[11]).array) entry.results ~= result.str;
            rows ~= entry;
        }
        return rows;
    }

    bool addEntry(string tenant, string vehicle, ServiceEntry entry) {
        import std.json : JSONValue;
        return db.scopedQuery(tenant, `INSERT INTO fleet_service(tenant,vehicle,id,kind,reference,starts,ends,
            meter_unit,meter_step,meter_limit,checklist)
            VALUES($1,$2,$3,$4,$5,$6::date,$7::date,$8,coalesce(nullif($9,'')::bigint,0),
            coalesce(nullif($10,'')::bigint,0),$11::jsonb) ON CONFLICT DO NOTHING RETURNING id`,
            [tenant,vehicle,entry.id,entry.kind,entry.reference,entry.starts,entry.ends,
             entry.unit,entry.interval,entry.limit,JSONValue(entry.checklist).toString()]).length == 1;
    }

    bool finish(string tenant, string vehicle, string id, string outcome, string today, string[] results) {
        import std.json : JSONValue;
        return db.scopedQuery(tenant, `UPDATE fleet_service SET outcome=$4,completed=$5::date,results=$6::jsonb
            WHERE tenant=$1 AND vehicle=$2 AND id=$3 AND completed IS NULL AND
            jsonb_array_length(checklist)=jsonb_array_length($6::jsonb) AND
            ((kind='inspection' AND $4 IN ('passed','failed')) OR (kind='maintenance' AND $4='done'))
            RETURNING id`, [tenant,vehicle,id,outcome,today,JSONValue(results).toString()]).length == 1;
    }
}
