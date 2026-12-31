-- Replace only the original exclusion from 047. Abort on unexpected schema drift.
DO $$
DECLARE old_constraint name;
BEGIN
    SELECT conname INTO STRICT old_constraint FROM pg_constraint
        WHERE conrelid='fleet_assignments'::regclass AND contype='x'
          AND pg_get_constraintdef(oid) LIKE '%daterange(starts, ends,%';
    EXECUTE format('ALTER TABLE fleet_assignments DROP CONSTRAINT %I',old_constraint);
END $$;

ALTER TABLE fleet_assignments
    ADD COLUMN drive_ref text NOT NULL DEFAULT '',
    ADD COLUMN drive_start time NOT NULL DEFAULT '00:00',
    ADD COLUMN drive_end time NOT NULL DEFAULT '24:00',
    ADD COLUMN loan_id text,
    ADD FOREIGN KEY (tenant,loan_id) REFERENCES fleet_plate_loans(tenant,id),
    ADD UNIQUE (tenant,loan_id),
    ADD CHECK ((drive_ref='' AND drive_start='00:00' AND drive_end='24:00' AND loan_id IS NULL)
        OR (octet_length(btrim(drive_ref)) BETWEEN 1 AND 80 AND starts=ends AND drive_start<drive_end)),
    ADD CHECK (NOT cancelled OR loan_id IS NULL),
    ADD CONSTRAINT fleet_booking_window EXCLUDE USING gist (
        int8range(slot,slot,'[]') WITH &&,
        tsrange(starts + drive_start, ends + drive_end,'[)') WITH &&
    ) WHERE (NOT cancelled);
