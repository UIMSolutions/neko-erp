ALTER TABLE neko_outbox ADD COLUMN attempts integer NOT NULL DEFAULT 0;
ALTER TABLE neko_outbox ADD COLUMN next_attempt_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE neko_outbox ADD COLUMN failed_at timestamptz;
CREATE TABLE neko_event_receipts (
 tenant text NOT NULL, event_id text NOT NULL, event_type text NOT NULL,
 received_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(tenant,event_id)
);
CREATE TABLE neko_module_disabled (
 tenant text NOT NULL, module_id text NOT NULL, PRIMARY KEY(tenant,module_id)
);
