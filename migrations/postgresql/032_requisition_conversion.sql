ALTER TABLE purchase_requisitions DROP CONSTRAINT purchase_requisitions_status_check;
ALTER TABLE purchase_requisitions ADD CONSTRAINT requisition_status CHECK(status IN ('draft','submitted','approved','rejected','cancelled','converted'));
ALTER TABLE purchase_orders ADD COLUMN requisition_id TEXT;
ALTER TABLE purchase_orders ADD CONSTRAINT purchase_requisition_fk FOREIGN KEY(tenant,requisition_id) REFERENCES purchase_requisitions(tenant,id);
CREATE UNIQUE INDEX purchase_order_once_per_requisition ON purchase_orders(tenant,requisition_id) WHERE requisition_id IS NOT NULL;
CREATE OR REPLACE FUNCTION requisition_guard_transition() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT ((OLD.status='draft' AND NEW.status IN ('submitted','cancelled')) OR (OLD.status='submitted' AND NEW.status IN ('approved','rejected')) OR (OLD.status='approved' AND NEW.status='converted')) OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'invalid_requisition_transition'; END IF;
 IF (to_jsonb(NEW)-ARRAY['status','version','reason']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['status','version','reason']) THEN RAISE EXCEPTION 'immutable_requisition'; END IF;
 IF NEW.status='converted' AND NOT EXISTS (SELECT 1 FROM purchase_orders WHERE tenant=NEW.tenant AND requisition_id=NEW.id AND organization=NEW.organization) THEN RAISE EXCEPTION 'missing_purchase_order'; END IF;
 RETURN NEW;
END; $$;
