CREATE TABLE neko_field_definitions (
 tenant TEXT NOT NULL, field_key TEXT NOT NULL, kind TEXT NOT NULL CHECK(kind IN ('text','integer','boolean')),
 label_de TEXT NOT NULL CHECK(length(label_de) BETWEEN 1 AND 120),
 label_en TEXT NOT NULL CHECK(length(label_en) BETWEEN 1 AND 120),
 PRIMARY KEY(tenant,field_key), UNIQUE(tenant,field_key,kind)
);
CREATE TABLE crm_custom_values (
 tenant TEXT NOT NULL, partner TEXT NOT NULL, field_key TEXT NOT NULL, kind TEXT NOT NULL,
 value TEXT NOT NULL CHECK(length(value)<=1000), version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,partner,field_key),
 FOREIGN KEY(tenant,partner) REFERENCES crm_customers(tenant,id),
 FOREIGN KEY(tenant,field_key,kind) REFERENCES neko_field_definitions(tenant,field_key,kind),
 CHECK(kind<>'boolean' OR value IN ('true','false'))
);
ALTER TABLE neko_field_definitions ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON neko_field_definitions USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
ALTER TABLE crm_custom_values ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON crm_custom_values USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
