CREATE TABLE inventory_movements (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,warehouse_id TEXT NOT NULL,location_id TEXT NOT NULL,product TEXT NOT NULL,
 product_name TEXT NOT NULL,unit TEXT NOT NULL,quantity BIGINT NOT NULL CHECK(quantity BETWEEN -1000000 AND 1000000 AND quantity<>0),
 reason TEXT NOT NULL CHECK(octet_length(reason) BETWEEN 1 AND 500),created BIGINT NOT NULL CHECK(created>=0),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),FOREIGN KEY(tenant,warehouse_id,location_id) REFERENCES inventory_locations(tenant,warehouse_id,id),
 FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id)
);
CREATE INDEX inventory_movement_stock ON inventory_movements(tenant,warehouse_id,location_id,product);
ALTER TABLE inventory_movements ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON inventory_movements USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
