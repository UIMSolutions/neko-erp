ALTER TABLE purchase_rfqs ADD UNIQUE(tenant,id,requisition_id);
ALTER TABLE purchase_requisition_lines ADD UNIQUE(tenant,requisition_id,line_no,quantity);
CREATE TABLE purchase_supplier_quotes (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,rfq_id TEXT NOT NULL,requisition_id TEXT NOT NULL,supplier TEXT NOT NULL,supplier_name TEXT NOT NULL,currency TEXT NOT NULL CHECK(currency IN ('EUR','USD','GBP','CHF')),created BIGINT NOT NULL CHECK(created>=0),valid_until BIGINT NOT NULL CHECK(valid_until>created AND valid_until<=253402300799),total_minor BIGINT NOT NULL CHECK(total_minor>=0),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),UNIQUE(tenant,id,requisition_id),FOREIGN KEY(tenant,rfq_id,requisition_id) REFERENCES purchase_rfqs(tenant,id,requisition_id),FOREIGN KEY(tenant,rfq_id,supplier) REFERENCES purchase_rfq_suppliers(tenant,rfq_id,supplier)
);
CREATE TABLE purchase_supplier_quote_lines (
 tenant TEXT NOT NULL,quote_id TEXT NOT NULL,requisition_id TEXT NOT NULL,line_no INTEGER NOT NULL CHECK(line_no BETWEEN 1 AND 20),quantity BIGINT NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),amount_minor BIGINT NOT NULL CHECK(amount_minor BETWEEN 0 AND 1000000000000),lead_days BIGINT NOT NULL CHECK(lead_days BETWEEN 0 AND 3650),
 PRIMARY KEY(tenant,quote_id,line_no),FOREIGN KEY(tenant,quote_id,requisition_id) REFERENCES purchase_supplier_quotes(tenant,id,requisition_id),FOREIGN KEY(tenant,requisition_id,line_no,quantity) REFERENCES purchase_requisition_lines(tenant,requisition_id,line_no,quantity)
);
CREATE INDEX supplier_quote_rfq ON purchase_supplier_quotes(tenant,rfq_id,currency,total_minor,id);
ALTER TABLE purchase_supplier_quotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_supplier_quote_lines ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON purchase_supplier_quotes USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON purchase_supplier_quote_lines USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
