CREATE TABLE crm_partner_roles (
 tenant TEXT NOT NULL, partner TEXT NOT NULL, role TEXT NOT NULL,
 active BOOLEAN NOT NULL DEFAULT true, version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,partner,role), FOREIGN KEY(tenant,partner) REFERENCES crm_customers(tenant,id),
 CHECK(role IN ('customer','supplier','prospect','carrier','service_provider','partner'))
);
CREATE TABLE crm_partner_links (
 tenant TEXT NOT NULL, partner TEXT NOT NULL, target TEXT NOT NULL, kind TEXT NOT NULL,
 active BOOLEAN NOT NULL DEFAULT true, starts BIGINT NOT NULL DEFAULT 0, ends BIGINT NOT NULL DEFAULT 0,
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,partner,target,kind),
 FOREIGN KEY(tenant,partner) REFERENCES crm_customers(tenant,id),
 FOREIGN KEY(tenant,target) REFERENCES crm_customers(tenant,id),
 CHECK(partner<>target), CHECK(kind IN ('parent_company','business_partner','service_provider')),
 CHECK(starts>=0 AND (ends=0 OR ends>starts))
);
ALTER TABLE crm_partner_roles ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON crm_partner_roles USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
ALTER TABLE crm_partner_links ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON crm_partner_links USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
