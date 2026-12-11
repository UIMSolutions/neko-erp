CREATE TABLE inventory_warehouses (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,name TEXT NOT NULL CHECK(octet_length(name) BETWEEN 1 AND 200),organization TEXT NOT NULL,
 status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive')),version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number)
);
CREATE TABLE inventory_locations (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,warehouse_id TEXT NOT NULL,parent_id TEXT,
 name TEXT NOT NULL CHECK(octet_length(name) BETWEEN 1 AND 200),kind TEXT NOT NULL CHECK(kind IN ('zone','storage','bin','inbound','outbound','quarantine')),
 status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive')),version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),UNIQUE(tenant,warehouse_id,id),
 FOREIGN KEY(tenant,warehouse_id) REFERENCES inventory_warehouses(tenant,id),
 FOREIGN KEY(tenant,warehouse_id,parent_id) REFERENCES inventory_locations(tenant,warehouse_id,id),CHECK(parent_id IS NULL OR parent_id<>id)
);
CREATE INDEX inventory_warehouse_scope ON inventory_warehouses(tenant,organization);
CREATE INDEX inventory_location_parent ON inventory_locations(tenant,warehouse_id,parent_id);
ALTER TABLE inventory_warehouses ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_locations ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON inventory_warehouses USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON inventory_locations USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
