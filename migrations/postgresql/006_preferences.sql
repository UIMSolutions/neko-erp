CREATE TABLE neko_preferences (
 tenant TEXT NOT NULL, username TEXT NOT NULL,
 language TEXT NOT NULL CHECK(language IN ('de','en')),
 theme TEXT NOT NULL CHECK(theme IN ('light','dark')),
 polling BOOLEAN NOT NULL DEFAULT true,
 PRIMARY KEY(tenant,username)
);
ALTER TABLE neko_preferences ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON neko_preferences USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE INDEX neko_notifications_inbox_idx ON neko_notifications(tenant,recipient,created_at DESC,event_id DESC);
