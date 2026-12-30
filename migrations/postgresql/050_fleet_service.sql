CREATE TABLE fleet_service (
    tenant text NOT NULL,
    vehicle text NOT NULL,
    id text NOT NULL,
    kind text NOT NULL CHECK (kind IN ('inspection','maintenance','warranty')),
    reference text NOT NULL CHECK (octet_length(btrim(reference)) BETWEEN 1 AND 120),
    starts date NOT NULL,
    ends date NOT NULL CHECK (ends >= starts),
    outcome text NOT NULL DEFAULT '',
    completed date,
    PRIMARY KEY (tenant,id),
    FOREIGN KEY (tenant,vehicle) REFERENCES fleet_vehicles(tenant,id),
    UNIQUE (tenant,vehicle,kind,reference,starts),
    CHECK (kind='warranty' OR starts=ends),
    CHECK ((completed IS NULL AND outcome='') OR
        (completed IS NOT NULL AND ((kind='inspection' AND outcome IN ('passed','failed'))
            OR (kind='maintenance' AND outcome='done'))))
);
ALTER TABLE fleet_service ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON fleet_service
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
