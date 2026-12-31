CREATE TABLE fleet_plate_loans (
    tenant text NOT NULL,
    vehicle text NOT NULL,
    id text NOT NULL,
    plate text NOT NULL CHECK (char_length(plate) BETWEEN 2 AND 16),
    trip text NOT NULL CHECK (octet_length(trip)<=80),
    issued timestamptz NOT NULL DEFAULT clock_timestamp(),
    returned timestamptz CHECK (returned>=issued),
    PRIMARY KEY (tenant,id),
    FOREIGN KEY (tenant,vehicle) REFERENCES fleet_vehicles(tenant,id)
);
CREATE UNIQUE INDEX fleet_plate_open ON fleet_plate_loans(tenant,plate) WHERE returned IS NULL;
CREATE UNIQUE INDEX fleet_vehicle_open ON fleet_plate_loans(tenant,vehicle) WHERE returned IS NULL;
CREATE INDEX fleet_plate_history ON fleet_plate_loans(tenant,vehicle,issued DESC);
ALTER TABLE fleet_plate_loans ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON fleet_plate_loans
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
