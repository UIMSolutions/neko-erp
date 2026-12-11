CREATE TABLE neko_number_ranges (
 tenant TEXT NOT NULL, range_key TEXT NOT NULL,
 last_value BIGINT NOT NULL CHECK(last_value > 0),
 PRIMARY KEY(tenant,range_key)
);
ALTER TABLE neko_number_ranges ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON neko_number_ranges
 USING (tenant = nullif(current_setting('neko.tenant_id',true),''))
 WITH CHECK (tenant = nullif(current_setting('neko.tenant_id',true),''));
ALTER TABLE crm_customers ADD COLUMN partner_number TEXT NOT NULL DEFAULT '';
CREATE UNIQUE INDEX crm_partner_number_unique ON crm_customers(tenant,partner_number) WHERE partner_number <> '';
