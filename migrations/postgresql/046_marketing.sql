CREATE TABLE crm_marketing_events (
    tenant text NOT NULL,
    id text NOT NULL,
    organization text NOT NULL,
    title text NOT NULL CHECK (octet_length(btrim(title)) BETWEEN 1 AND 160),
    event_date date NOT NULL,
    PRIMARY KEY (tenant,id)
);
CREATE TABLE crm_marketing_registrations (
    tenant text NOT NULL,
    event_id text NOT NULL,
    customer_id text NOT NULL,
    PRIMARY KEY (tenant,event_id,customer_id),
    FOREIGN KEY (tenant,event_id) REFERENCES crm_marketing_events(tenant,id),
    FOREIGN KEY (tenant,customer_id) REFERENCES crm_customers(tenant,id)
);
ALTER TABLE crm_marketing_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE crm_marketing_registrations ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON crm_marketing_events
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON crm_marketing_registrations
    USING (tenant=nullif(current_setting('neko.tenant_id',true),''))
    WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
