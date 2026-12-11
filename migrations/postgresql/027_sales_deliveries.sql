CREATE TABLE sales_deliveries (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,order_id TEXT NOT NULL,
 created BIGINT NOT NULL CHECK(created>=0), shipping_address TEXT NOT NULL,
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),UNIQUE(tenant,id,order_id),
 FOREIGN KEY(tenant,order_id) REFERENCES sales_orders(tenant,id)
);
CREATE TABLE sales_delivery_lines (
 tenant TEXT NOT NULL,delivery_id TEXT NOT NULL,order_id TEXT NOT NULL,line_no INTEGER NOT NULL,
 quantity BIGINT NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),
 PRIMARY KEY(tenant,delivery_id,line_no),
 FOREIGN KEY(tenant,delivery_id,order_id) REFERENCES sales_deliveries(tenant,id,order_id),
 FOREIGN KEY(tenant,order_id,line_no) REFERENCES sales_order_lines(tenant,order_id,line_no)
);
CREATE INDEX sales_delivery_order ON sales_deliveries(tenant,order_id);
CREATE INDEX sales_delivery_line_order ON sales_delivery_lines(tenant,order_id,line_no);
ALTER TABLE sales_deliveries ENABLE ROW LEVEL SECURITY;
ALTER TABLE sales_delivery_lines ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON sales_deliveries USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON sales_delivery_lines USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
