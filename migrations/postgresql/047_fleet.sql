CREATE TABLE fleet_vehicles (
    tenant text NOT NULL,
    id text NOT NULL,
    slot bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
    organization text NOT NULL,
    fleet_number text NOT NULL CHECK (fleet_number ~ '^[A-Z0-9][A-Z0-9.-]{0,31}$'),
    model text NOT NULL CHECK (octet_length(btrim(model)) BETWEEN 1 AND 120),
    plate text NOT NULL CHECK (octet_length(plate) <= 32),
    PRIMARY KEY (tenant,id),
    UNIQUE (tenant,fleet_number),
    UNIQUE (tenant,slot)
);

-- A single-point int8range uses the built-in GiST operator class, without btree_gist.
-- slot is generated globally and bound to the tenant by the composite foreign key.
CREATE TABLE fleet_assignments (
    tenant text NOT NULL,
    id text NOT NULL,
    slot bigint NOT NULL,
    destination text NOT NULL CHECK (destination <> ''),
    starts date NOT NULL,
    ends date NOT NULL CHECK (ends >= starts),
    cancelled boolean NOT NULL DEFAULT false,
    PRIMARY KEY (tenant,id),
    FOREIGN KEY (tenant,slot) REFERENCES fleet_vehicles(tenant,slot),
    EXCLUDE USING gist (int8range(slot,slot,'[]') WITH &&, daterange(starts,ends,'[]') WITH &&)
        WHERE (NOT cancelled)
);
CREATE INDEX fleet_schedule ON fleet_assignments (tenant,slot,starts) WHERE NOT cancelled;
ALTER TABLE fleet_vehicles ENABLE ROW LEVEL SECURITY;
ALTER TABLE fleet_assignments ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON fleet_vehicles
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON fleet_assignments
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
