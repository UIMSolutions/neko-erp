CREATE TABLE pim_suppliers (
 tenant TEXT NOT NULL, product TEXT NOT NULL, id TEXT NOT NULL, partner TEXT NOT NULL,
 sku TEXT NOT NULL CHECK(length(sku) BETWEEN 1 AND 100),
 lead_days BIGINT NOT NULL CHECK(lead_days BETWEEN 0 AND 3650),
 minimum BIGINT NOT NULL CHECK(minimum BETWEEN 1 AND 1000000000),
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,product,id), UNIQUE(tenant,product,partner),
 FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id),
 FOREIGN KEY(tenant,partner) REFERENCES crm_customers(tenant,id)
);
ALTER TABLE pim_suppliers ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON pim_suppliers USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
