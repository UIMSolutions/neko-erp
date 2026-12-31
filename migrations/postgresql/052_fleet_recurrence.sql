ALTER TABLE fleet_service
    ADD COLUMN repeat_days integer NOT NULL DEFAULT 0,
    ADD COLUMN previous_id text,
    ADD CHECK (repeat_days=0 OR (kind='maintenance' AND repeat_days BETWEEN 1 AND 3650)),
    ADD CHECK (previous_id IS NULL OR (repeat_days>0 AND previous_id<>id)),
    ADD UNIQUE (tenant,vehicle,id),
    ADD UNIQUE (tenant,previous_id),
    ADD FOREIGN KEY (tenant,vehicle,previous_id) REFERENCES fleet_service(tenant,vehicle,id);
