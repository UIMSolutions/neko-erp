CREATE TABLE neko_notifications (
 tenant text NOT NULL, recipient text NOT NULL, event_id text NOT NULL,
 template text NOT NULL CHECK(template IN ('customer_created')),
 created_at timestamptz NOT NULL DEFAULT now(), read_at timestamptz,
 PRIMARY KEY(tenant,recipient,event_id)
);
CREATE INDEX neko_notifications_inbox ON neko_notifications(tenant,recipient,created_at DESC,event_id);
CREATE INDEX neko_outbox_due ON neko_outbox(tenant,next_attempt_at,created_at) WHERE published_at IS NULL AND failed_at IS NULL;
ALTER TABLE neko_notifications ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON neko_notifications USING (tenant = nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant = nullif(current_setting('neko.tenant_id',true),''));
