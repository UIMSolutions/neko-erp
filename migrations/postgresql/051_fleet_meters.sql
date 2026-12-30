CREATE TABLE fleet_meters (
    tenant text NOT NULL,
    vehicle text NOT NULL,
    unit text NOT NULL CHECK (unit IN ('km','h')),
    reading bigint NOT NULL CHECK (reading BETWEEN 0 AND 999999999),
    recorded timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (tenant,vehicle,unit),
    FOREIGN KEY (tenant,vehicle) REFERENCES fleet_vehicles(tenant,id)
);
CREATE TABLE fleet_meter_log (
    LIKE fleet_meters INCLUDING CONSTRAINTS,
    PRIMARY KEY (tenant,vehicle,unit,reading),
    FOREIGN KEY (tenant,vehicle,unit) REFERENCES fleet_meters(tenant,vehicle,unit)
);
ALTER TABLE fleet_meters ENABLE ROW LEVEL SECURITY;
ALTER TABLE fleet_meter_log ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON fleet_meters
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON fleet_meter_log
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));

ALTER TABLE fleet_service
    ADD COLUMN meter_unit text NOT NULL DEFAULT '',
    ADD COLUMN meter_step bigint NOT NULL DEFAULT 0,
    ADD COLUMN meter_limit bigint NOT NULL DEFAULT 0,
    ADD COLUMN checklist jsonb NOT NULL DEFAULT '[]',
    ADD COLUMN results jsonb NOT NULL DEFAULT '[]',
    ADD CHECK ((meter_unit='' AND meter_step=0 AND meter_limit=0) OR
        (meter_unit IN ('km','h') AND meter_limit BETWEEN 1 AND 999999999 AND
        ((kind='maintenance' AND meter_step BETWEEN 1 AND meter_limit) OR
         (kind='warranty' AND meter_step=0)))),
    ADD CHECK (jsonb_array_length(checklist) BETWEEN 0 AND 12 AND
        (kind='inspection' OR checklist='[]') AND
        jsonb_array_length(results)=CASE WHEN completed IS NULL THEN 0 ELSE jsonb_array_length(checklist) END);
