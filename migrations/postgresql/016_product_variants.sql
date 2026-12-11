CREATE TABLE pim_variants (
 tenant TEXT NOT NULL, product TEXT NOT NULL, id TEXT NOT NULL,
 sku TEXT NOT NULL CHECK(length(sku) BETWEEN 1 AND 64),
 name TEXT NOT NULL CHECK(length(name) BETWEEN 1 AND 200),
 color TEXT NOT NULL CHECK(length(color)<=100), size TEXT NOT NULL CHECK(length(size)<=100),
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,product,id), UNIQUE(tenant,sku),
 FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id)
);
ALTER TABLE pim_variants ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON pim_variants USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
