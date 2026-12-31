CREATE TABLE fleet_plate_stock (
    tenant text NOT NULL,
    plate text NOT NULL CHECK (char_length(plate) BETWEEN 2 AND 16),
    organization text NOT NULL,
    active boolean NOT NULL DEFAULT true,
    slot bigint GENERATED ALWAYS AS IDENTITY UNIQUE,
    PRIMARY KEY (tenant,plate),
    UNIQUE (tenant,slot)
);

-- Run as schema owner. Preserve every loan and prefer the current custodian.
INSERT INTO fleet_plate_stock(tenant,plate,organization)
SELECT DISTINCT ON (l.tenant,l.plate) l.tenant,l.plate,v.organization
FROM fleet_plate_loans l JOIN fleet_vehicles v ON v.tenant=l.tenant AND v.id=l.vehicle
ORDER BY l.tenant,l.plate,(l.returned IS NULL) DESC,l.issued DESC,l.id;

ALTER TABLE fleet_plate_stock ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON fleet_plate_stock
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));

ALTER TABLE fleet_plate_loans ADD FOREIGN KEY (tenant,plate) REFERENCES fleet_plate_stock(tenant,plate);
ALTER TABLE fleet_assignments
    ADD COLUMN plate_slot bigint,
    ADD FOREIGN KEY (tenant,plate_slot) REFERENCES fleet_plate_stock(tenant,slot),
    ADD CHECK (plate_slot IS NULL OR drive_ref<>''),
    ADD CONSTRAINT fleet_plate_window EXCLUDE USING gist (
        int8range(plate_slot,plate_slot,'[]') WITH &&,
        tsrange(starts + drive_start, ends + drive_end,'[)') WITH &&
    ) WHERE (plate_slot IS NOT NULL AND loan_id IS NULL AND NOT cancelled);

CREATE INDEX fleet_plate_pending ON fleet_assignments(tenant,plate_slot,ends)
    WHERE NOT cancelled AND loan_id IS NULL AND plate_slot IS NOT NULL;
