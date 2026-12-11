CREATE TABLE purchase_requisitions (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,organization TEXT NOT NULL,requester TEXT NOT NULL,purpose TEXT NOT NULL CHECK(octet_length(purpose) BETWEEN 1 AND 500),created BIGINT NOT NULL CHECK(created>=0),
 status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','submitted','approved','rejected','cancelled')),version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),reason TEXT NOT NULL DEFAULT '' CHECK(octet_length(reason)<=500 AND ((status IN ('rejected','cancelled') AND length(btrim(reason))>0) OR (status NOT IN ('rejected','cancelled') AND reason=''))),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number)
);
CREATE TABLE purchase_requisition_lines (
 tenant TEXT NOT NULL,requisition_id TEXT NOT NULL,line_no INTEGER NOT NULL CHECK(line_no BETWEEN 1 AND 20),product TEXT NOT NULL,product_number TEXT NOT NULL,product_name TEXT NOT NULL,unit TEXT NOT NULL,quantity BIGINT NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),required_at BIGINT NOT NULL CHECK(required_at BETWEEN 0 AND 253402300799),
 PRIMARY KEY(tenant,requisition_id,line_no),UNIQUE(tenant,requisition_id,product),FOREIGN KEY(tenant,requisition_id) REFERENCES purchase_requisitions(tenant,id),FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id)
);
CREATE INDEX requisition_scope ON purchase_requisitions(tenant,organization,id);
ALTER TABLE purchase_requisitions ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_requisition_lines ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON purchase_requisitions USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON purchase_requisition_lines USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE FUNCTION requisition_guard_transition() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT ((OLD.status='draft' AND NEW.status IN ('submitted','cancelled')) OR (OLD.status='submitted' AND NEW.status IN ('approved','rejected'))) OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'invalid_requisition_transition'; END IF;
 IF (to_jsonb(NEW)-ARRAY['status','version','reason']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['status','version','reason']) THEN RAISE EXCEPTION 'immutable_requisition'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER requisition_guard_transition BEFORE UPDATE ON purchase_requisitions FOR EACH ROW EXECUTE FUNCTION requisition_guard_transition();
