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
        foreach (r; db.scopedQuery(tenant, `SELECT a.id,a.destination,to_char(a.starts,'YYYY-MM-DD'),to_char(a.ends,'YYYY-MM-DD'),
            a.drive_ref,left(a.drive_start::text,5),left(a.drive_end::text,5),
            CASE WHEN a.loan_id IS NULL THEN '' WHEN l.returned IS NULL THEN 'issued' ELSE 'returned' END,
            coalesce(l.plate,p.plate,'')
            FROM fleet_assignments a JOIN fleet_vehicles v USING(tenant,slot)
            LEFT JOIN fleet_plate_stock p ON p.tenant=a.tenant AND p.slot=a.plate_slot
            LEFT JOIN fleet_plate_loans l ON l.tenant=a.tenant AND l.id=a.loan_id AND l.vehicle=v.id
            WHERE v.tenant=$1 AND v.id=$2 AND NOT a.cancelled
              AND a.starts <= $4::date AND a.ends >= $3::date ORDER BY a.starts,a.drive_start`, [tenant,vehicle,starts,ends]))
            rows ~= Assignment(r[0],r[1],r[2],r[3],r[4],r[4].length ? r[5] : "",
                r[4].length ? r[6] : "",r[7],r[8]);
        return rows;
    }

    private enum stockStatus = `CASE WHEN NOT p.active THEN 'disabled'
        WHEN EXISTS (SELECT 1 FROM fleet_plate_loans l WHERE l.tenant=p.tenant
            AND l.plate=p.plate AND l.returned IS NULL) THEN 'issued'
        WHEN EXISTS (SELECT 1 FROM fleet_assignments a WHERE a.tenant=p.tenant
            AND a.plate_slot=p.slot AND NOT a.cancelled AND a.loan_id IS NULL
            AND a.ends+a.drive_end > (statement_timestamp() AT TIME ZONE 'UTC')) THEN 'reserved'
        ELSE 'available' END`;

    StockPlate[] stock(string tenant, string vehicle) {
        StockPlate[] result;
        foreach (r; db.scopedQuery(tenant, `SELECT p.plate,` ~ stockStatus ~ `
            FROM fleet_plate_stock p JOIN fleet_vehicles v USING(tenant,organization)
            WHERE p.tenant=$1 AND v.id=$2 ORDER BY p.plate`, [tenant,vehicle]))
            result ~= StockPlate(r[0],r[1]);
        return result;
    }

    // Acquire the stock lock before reading availability in a fresh READ COMMITTED
    // statement. Direct lending, dispatch, scheduling and retirement share this lock.
    private bool withPlate(string tenant, string vehicle, string plate, bool delegate(string,string) work) {
        bool ok;
        db.transaction({
            auto row = db.scopedQuery(tenant, `SELECT p.slot FROM fleet_plate_stock p
                JOIN fleet_vehicles v USING(tenant,organization)
                WHERE p.tenant=$1 AND v.id=$2 AND p.plate=$3 FOR UPDATE OF p`, [tenant,vehicle,plate]);
            if (!row.length) return;
            auto status = db.scopedQuery(tenant,`SELECT ` ~ stockStatus ~ `
                FROM fleet_plate_stock p WHERE p.tenant=$1 AND p.plate=$2`,[tenant,plate]);
            ok = work(row[0][0],status[0][0]);
        });
        return ok;
    }

    bool manageStock(string tenant, string vehicle, string plate, string action) {
        if (action == "register")
            return db.scopedQuery(tenant, `INSERT INTO fleet_plate_stock(tenant,organization,plate)
                SELECT tenant,organization,$3 FROM fleet_vehicles WHERE tenant=$1 AND id=$2
                ON CONFLICT DO NOTHING RETURNING plate`,[tenant,vehicle,plate]).length == 1;
        return withPlate(tenant,vehicle,plate,(slot,status) {
            if (status != (action=="enable" ? "disabled" : "available")) return false;
            return db.scopedQuery(tenant,`UPDATE fleet_plate_stock SET active=$3::boolean
                WHERE tenant=$1 AND slot=$2 RETURNING slot`,[tenant,slot,action=="enable" ? "true" : "false"]).length == 1;
        });
    }

    bool reserve(string tenant, string vehicle, Assignment a) {
        bool insertBooking(string slot, string status) {
            if (status=="issued" || status=="disabled") return false;
            return db.scopedQuery(tenant, `INSERT INTO fleet_assignments(tenant,id,slot,destination,starts,ends,
                drive_ref,drive_start,drive_end,plate_slot)
                SELECT tenant,$3,slot,$4,$5::date,$6::date,$7,$8::time,$9::time,nullif($10,'')::bigint
                FROM fleet_vehicles WHERE tenant=$1 AND id=$2
                ON CONFLICT DO NOTHING RETURNING id`, [tenant,vehicle,a.id,a.destination,a.starts,a.ends,
                a.reference,a.reference.length ? a.begins : "00:00",a.reference.length ? a.until : "24:00",slot]).length == 1;
        }
        if (!a.plate.length) return insertBooking("","");
        return withPlate(tenant,vehicle,a.plate,&insertBooking);
    }

    bool cancel(string tenant, string vehicle, string id, string destination) {
        return db.scopedQuery(tenant, `UPDATE fleet_assignments a SET cancelled=true
            FROM fleet_vehicles v WHERE v.tenant=$1 AND v.id=$2 AND a.tenant=v.tenant AND a.slot=v.slot
              AND a.id=$3 AND a.destination=$4 AND a.loan_id IS NULL AND NOT a.cancelled RETURNING a.id`,
            [tenant,vehicle,id,destination]).length == 1;
    }

    PlateLoan[] loans(string tenant, string vehicle) {
        PlateLoan[] rows;
        foreach (r; db.scopedQuery(tenant, `SELECT id,plate,trip,
            to_char(issued AT TIME ZONE 'UTC','YYYY-MM-DD HH24:MI:SS'),
            coalesce(to_char(returned AT TIME ZONE 'UTC','YYYY-MM-DD HH24:MI:SS'),'')
            FROM fleet_plate_loans WHERE tenant=$1 AND vehicle=$2
            ORDER BY returned IS NULL DESC,issued DESC,id LIMIT 25`, [tenant,vehicle]))
            rows ~= PlateLoan(r[0],r[1],r[2],r[3],r[4]);
        return rows;
    }

    bool dispatch(string tenant, string vehicle, string destination, string drive, PlateLoan loan) {
        return withPlate(tenant,vehicle,loan.plate,(slot,status) {
            if (status=="disabled" || status=="issued") return false;
            return db.scopedQuery(tenant, `WITH booking AS (
                SELECT a.id,a.drive_ref FROM fleet_assignments a JOIN fleet_vehicles v USING(tenant,slot)
                WHERE a.tenant=$1 AND v.id=$2 AND a.destination=$3 AND a.id=$4 AND a.drive_ref<>''
                  AND NOT a.cancelled AND a.loan_id IS NULL
                  AND (a.plate_slot=$7::bigint OR (a.plate_slot IS NULL AND NOT EXISTS (
                      SELECT 1 FROM fleet_assignments other WHERE other.tenant=$1 AND other.plate_slot=$7::bigint
                        AND NOT other.cancelled AND other.loan_id IS NULL AND tsrange(other.starts+other.drive_start,other.ends+other.drive_end,'[)')
                            && tsrange(a.starts+a.drive_start,a.ends+a.drive_end,'[)'))))
                  AND tsrange(a.starts+a.drive_start,a.ends+a.drive_end,'[)') @> (statement_timestamp() AT TIME ZONE 'UTC')
                FOR UPDATE OF a
            ), issued AS (
                INSERT INTO fleet_plate_loans(tenant,vehicle,id,plate,trip)
                SELECT $1,$2,$5,$6,drive_ref FROM booking
                ON CONFLICT DO NOTHING RETURNING id
            )
            UPDATE fleet_assignments a SET loan_id=issued.id FROM issued
            WHERE a.tenant=$1 AND a.id=$4 RETURNING a.id`,
                [tenant,vehicle,destination,drive,loan.id,loan.plate,slot]).length == 1;
        });
    }

    bool issuePlate(string tenant, string vehicle, PlateLoan loan) {
        return withPlate(tenant,vehicle,loan.plate,(slot,status) {
            if (status != "available") return false;
            return db.scopedQuery(tenant, `INSERT INTO fleet_plate_loans(tenant,vehicle,id,plate,trip)
                VALUES($1,$2,$3,$4,$5) ON CONFLICT DO NOTHING RETURNING id`,
                [tenant,vehicle,loan.id,loan.plate,loan.trip]).length == 1;
        });
    }

    bool returnPlate(string tenant, string vehicle, string id) {
        return db.scopedQuery(tenant, `UPDATE fleet_plate_loans SET returned=clock_timestamp()
            WHERE tenant=$1 AND vehicle=$2 AND id=$3 AND returned IS NULL RETURNING id`,
            [tenant,vehicle,id]).length == 1;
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
            checklist,results,coalesce(nullif(repeat_days,0)::text,''),coalesce(previous_id,'')
            FROM fleet_service WHERE tenant=$1 AND vehicle=$2
            ORDER BY completed IS NOT NULL,ends,id`, [tenant,vehicle])) {
            auto entry = ServiceEntry(r[0],r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]);
            foreach (label; parseJSON(r[10]).array) entry.checklist ~= label.str;
            foreach (result; parseJSON(r[11]).array) entry.results ~= result.str;
            entry.repeatDays = r[12];
            entry.previousId = r[13];
            rows ~= entry;
        }
        return rows;
    }

    bool addEntry(string tenant, string vehicle, ServiceEntry entry) {
        import std.json : JSONValue;
        return db.scopedQuery(tenant, `INSERT INTO fleet_service(tenant,vehicle,id,kind,reference,starts,ends,
            meter_unit,meter_step,meter_limit,checklist,repeat_days)
            VALUES($1,$2,$3,$4,$5,$6::date,$7::date,$8,coalesce(nullif($9,'')::bigint,0),
            coalesce(nullif($10,'')::bigint,0),$11::jsonb,coalesce(nullif($12,'')::int,0))
            ON CONFLICT DO NOTHING RETURNING id`,
            [tenant,vehicle,entry.id,entry.kind,entry.reference,entry.starts,entry.ends,
             entry.unit,entry.interval,entry.limit,JSONValue(entry.checklist).toString(),entry.repeatDays]).length == 1;
    }

    string finish(string tenant, string vehicle, string id, string outcome, string today,
                  string[] results, bool stop, string nextId) {
        import std.json : JSONValue;
        // Lock the original before inserting a successor. Only close it if the
        // insert succeeded or no successor was requested.
        auto rows = db.scopedQuery(tenant, `WITH candidate AS (
            SELECT s.*, $5::date + repeat_days AS next_date,
                CASE WHEN meter_unit='' THEN 0 ELSE m.reading + meter_step END AS next_limit
            FROM fleet_service s LEFT JOIN fleet_meters m
                ON (m.tenant,m.vehicle,m.unit)=(s.tenant,s.vehicle,s.meter_unit)
            WHERE s.tenant=$1 AND s.vehicle=$2 AND s.id=$3 AND s.completed IS NULL
              AND jsonb_array_length(s.checklist)=jsonb_array_length($6::jsonb)
              AND ((s.kind='inspection' AND $4 IN ('passed','failed')) OR (s.kind='maintenance' AND $4='done'))
              AND (NOT $7::boolean OR repeat_days>0)
            FOR UPDATE OF s
        ), successor AS (
            INSERT INTO fleet_service(tenant,vehicle,id,kind,reference,starts,ends,
                meter_unit,meter_step,meter_limit,repeat_days,previous_id)
            SELECT tenant,vehicle,$8,kind,reference,next_date,next_date,
                meter_unit,meter_step,next_limit,repeat_days,id
            FROM candidate WHERE repeat_days>0 AND NOT $7::boolean AND next_limit<=999999999
            ON CONFLICT DO NOTHING RETURNING previous_id
        ), closed AS (
            UPDATE fleet_service s SET outcome=$4,completed=$5::date,results=$6::jsonb
            FROM candidate c WHERE s.tenant=$1 AND s.vehicle=$2 AND s.id=c.id AND s.completed IS NULL
              AND (c.repeat_days=0 OR $7::boolean OR EXISTS (SELECT 1 FROM successor WHERE previous_id=c.id))
            RETURNING s.id
        ) SELECT CASE WHEN EXISTS (SELECT 1 FROM closed) THEN 'ok'
            WHEN EXISTS (SELECT 1 FROM candidate) THEN 'follow_up_conflict'
            ELSE 'entry_not_open' END`,
            [tenant,vehicle,id,outcome,today,JSONValue(results).toString(),stop ? "true" : "false",nextId]);
        return rows[0][0] == "ok" ? "" : rows[0][0];
    }
}
