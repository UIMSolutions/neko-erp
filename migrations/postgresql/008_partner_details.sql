CREATE TABLE crm_partner_details (
 tenant TEXT NOT NULL, partner TEXT NOT NULL, id TEXT NOT NULL,
 kind TEXT NOT NULL CHECK(kind IN ('address','contact')),
 category TEXT NOT NULL, name TEXT NOT NULL, street TEXT NOT NULL,
 postal TEXT NOT NULL, city TEXT NOT NULL, country TEXT NOT NULL,
 email TEXT NOT NULL, phone TEXT NOT NULL, channel TEXT NOT NULL,
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,partner,id),
 FOREIGN KEY(tenant,partner) REFERENCES crm_customers(tenant,id),
 CHECK((kind='address' AND category IN ('billing','shipping','other') AND length(street)>0 AND length(city)>0 AND length(country)=2 AND email='' AND phone='' AND channel='') OR
 (kind='contact' AND category IN ('general','sales','purchase','finance') AND length(name)>0 AND street='' AND postal='' AND city='' AND country='' AND channel IN ('none','email','phone') AND (channel<>'email' OR email<>'') AND (channel<>'phone' OR phone<>'')))
);
CREATE INDEX crm_partner_details_kind_idx ON crm_partner_details(tenant,partner,kind,id);
ALTER TABLE crm_partner_details ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON crm_partner_details USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
