CREATE TABLE purchase_rfqs (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,requisition_id TEXT NOT NULL,organization TEXT NOT NULL,created BIGINT NOT NULL CHECK(created>=0),deadline BIGINT NOT NULL CHECK(deadline>created AND deadline<=253402300799),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),FOREIGN KEY(tenant,requisition_id) REFERENCES purchase_requisitions(tenant,id)
);
CREATE TABLE purchase_rfq_suppliers (
 tenant TEXT NOT NULL,rfq_id TEXT NOT NULL,supplier TEXT NOT NULL,supplier_name TEXT NOT NULL,
 PRIMARY KEY(tenant,rfq_id,supplier),FOREIGN KEY(tenant,rfq_id) REFERENCES purchase_rfqs(tenant,id),FOREIGN KEY(tenant,supplier) REFERENCES crm_customers(tenant,id)
);
CREATE INDEX rfq_scope ON purchase_rfqs(tenant,organization,id);
ALTER TABLE purchase_rfqs ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_rfq_suppliers ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON purchase_rfqs USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON purchase_rfq_suppliers USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
