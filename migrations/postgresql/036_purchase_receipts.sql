CREATE TABLE purchase_receipts (
 tenant TEXT NOT NULL,id TEXT NOT NULL,number TEXT NOT NULL,order_id TEXT NOT NULL,
 created BIGINT NOT NULL CHECK(created>=0),
 PRIMARY KEY(tenant,id),UNIQUE(tenant,number),UNIQUE(tenant,id,order_id),
 FOREIGN KEY(tenant,order_id) REFERENCES purchase_orders(tenant,id)
);
CREATE TABLE purchase_receipt_lines (
 tenant TEXT NOT NULL,receipt_id TEXT NOT NULL,order_id TEXT NOT NULL,line_no INTEGER NOT NULL,
 quantity BIGINT NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),
 PRIMARY KEY(tenant,receipt_id,line_no),
 FOREIGN KEY(tenant,receipt_id,order_id) REFERENCES purchase_receipts(tenant,id,order_id),
 FOREIGN KEY(tenant,order_id,line_no) REFERENCES purchase_order_lines(tenant,order_id,line_no)
);
CREATE INDEX purchase_receipt_order ON purchase_receipts(tenant,order_id);
CREATE INDEX purchase_receipt_line_order ON purchase_receipt_lines(tenant,order_id,line_no);
ALTER TABLE purchase_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_receipt_lines ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON purchase_receipts USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE POLICY tenant_scope ON purchase_receipt_lines USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));

-- Drafts reserve quantities; posted receipts confirm receipt without stock posting.
ALTER TABLE purchase_receipts ADD COLUMN status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','posted','cancelled'));
ALTER TABLE purchase_receipts ADD COLUMN version BIGINT NOT NULL DEFAULT 1 CHECK(version>0);
ALTER TABLE purchase_receipts ADD COLUMN cancellation_reason TEXT NOT NULL DEFAULT '' CHECK(octet_length(cancellation_reason)<=500 AND ((status='cancelled' AND length(btrim(cancellation_reason))>0) OR (status<>'cancelled' AND cancellation_reason='')));
CREATE FUNCTION receipt_guard_transition() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.version<>OLD.version+1 OR NOT (OLD.status='draft' AND NEW.status IN ('posted','cancelled')) THEN
  RAISE EXCEPTION 'invalid_receipt_transition';
 END IF;
 IF NEW.tenant<>OLD.tenant OR NEW.id<>OLD.id OR NEW.order_id<>OLD.order_id OR NEW.number<>OLD.number OR NEW.created<>OLD.created THEN RAISE EXCEPTION 'immutable_receipt'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER receipt_guard_transition BEFORE UPDATE ON purchase_receipts FOR EACH ROW EXECUTE FUNCTION receipt_guard_transition();
