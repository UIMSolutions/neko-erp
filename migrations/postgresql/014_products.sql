CREATE TABLE pim_products (
 tenant TEXT NOT NULL, id TEXT NOT NULL, number TEXT NOT NULL,
 name TEXT NOT NULL CHECK(length(name) BETWEEN 1 AND 200),
 organization TEXT NOT NULL,
 kind TEXT NOT NULL CHECK(kind IN ('goods','service','material','assembly')),
 unit TEXT NOT NULL CHECK(unit IN ('EA','KG','M','L','H')),
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,id), UNIQUE(tenant,number)
);
CREATE INDEX pim_products_scope ON pim_products(tenant,organization,id);
ALTER TABLE pim_products ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON pim_products USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
