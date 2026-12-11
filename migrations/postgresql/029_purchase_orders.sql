CREATE UNIQUE INDEX purchase_supplier_identity ON pim_suppliers(tenant,product,id,partner);
CREATE TABLE purchase_orders (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,organization TEXT NOT NULL,
 supplier TEXT NOT NULL,supplier_name TEXT NOT NULL,currency TEXT NOT NULL CHECK(currency IN ('EUR','USD','GBP','CHF')),
 created BIGINT NOT NULL CHECK(created>=0),total_minor BIGINT NOT NULL CHECK(total_minor>=0),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status='draft'),version BIGINT NOT NULL DEFAULT 1 CHECK(version=1),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),UNIQUE(tenant,id,supplier),FOREIGN KEY(tenant,supplier) REFERENCES crm_customers(tenant,id)
);
CREATE TABLE purchase_order_lines (
 tenant TEXT NOT NULL,order_id TEXT NOT NULL,line_no INTEGER NOT NULL CHECK(line_no BETWEEN 1 AND 20),
 supplier TEXT NOT NULL,product TEXT NOT NULL,product_number TEXT NOT NULL,product_name TEXT NOT NULL,unit TEXT NOT NULL,price_id TEXT NOT NULL,
 relation_id TEXT NOT NULL,supplier_sku TEXT NOT NULL CHECK(length(supplier_sku) BETWEEN 1 AND 100),
 quantity BIGINT NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),amount_minor BIGINT NOT NULL CHECK(amount_minor BETWEEN 0 AND 1000000000000),
 lead_days BIGINT NOT NULL CHECK(lead_days BETWEEN 0 AND 3650),minimum BIGINT NOT NULL CHECK(minimum BETWEEN 1 AND 1000000 AND quantity>=minimum),
 PRIMARY KEY(tenant,order_id,line_no),UNIQUE(tenant,order_id,product),
 FOREIGN KEY(tenant,order_id,supplier) REFERENCES purchase_orders(tenant,id,supplier),
 FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id),FOREIGN KEY(tenant,product,price_id) REFERENCES pim_prices(tenant,product,id),
 FOREIGN KEY(tenant,product,relation_id,supplier) REFERENCES pim_suppliers(tenant,product,id,partner)
);
CREATE INDEX purchase_order_scope ON purchase_orders(tenant,organization,id);
ALTER TABLE purchase_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_order_lines ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON purchase_orders USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON purchase_order_lines USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
