CREATE TABLE sales_quotations (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,organization TEXT NOT NULL,
 customer TEXT NOT NULL,customer_name TEXT NOT NULL, currency TEXT NOT NULL CHECK(currency IN ('EUR','USD','GBP','CHF')),
 created BIGINT NOT NULL CHECK(created>=0), total_minor BIGINT NOT NULL CHECK(total_minor>=0),
 valid_until BIGINT NOT NULL CHECK(valid_until>created AND valid_until-created<=31622400),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),FOREIGN KEY(tenant,customer) REFERENCES crm_customers(tenant,id)
);
CREATE TABLE sales_quotation_lines (
 tenant TEXT NOT NULL,order_id TEXT NOT NULL,line_no INTEGER NOT NULL CHECK(line_no BETWEEN 1 AND 20),
 product TEXT NOT NULL,product_number TEXT NOT NULL,product_name TEXT NOT NULL,unit TEXT NOT NULL,price_id TEXT NOT NULL,
 quantity BIGINT NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),amount_minor BIGINT NOT NULL CHECK(amount_minor BETWEEN 0 AND 1000000000000),
 PRIMARY KEY(tenant,order_id,line_no),UNIQUE(tenant,order_id,product),
 FOREIGN KEY(tenant,order_id) REFERENCES sales_quotations(tenant,id),FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id),FOREIGN KEY(tenant,product,price_id) REFERENCES pim_prices(tenant,product,id)
);
CREATE INDEX sales_quotation_scope ON sales_quotations(tenant,organization,id);
ALTER TABLE sales_quotations ENABLE ROW LEVEL SECURITY;
ALTER TABLE sales_quotation_lines ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON sales_quotations USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON sales_quotation_lines USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
