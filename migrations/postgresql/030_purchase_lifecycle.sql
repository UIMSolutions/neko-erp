-- Replace the initial draft-only constraints without changing existing orders.
ALTER TABLE purchase_orders DROP CONSTRAINT purchase_orders_status_check;
ALTER TABLE purchase_orders DROP CONSTRAINT purchase_orders_version_check;
ALTER TABLE purchase_orders ADD CONSTRAINT purchase_status CHECK(status IN ('draft','released','cancelled'));
ALTER TABLE purchase_orders ADD CONSTRAINT purchase_version CHECK(version>0);
ALTER TABLE purchase_orders ADD COLUMN cancellation_reason TEXT NOT NULL DEFAULT '' CHECK(octet_length(cancellation_reason)<=500 AND ((status='cancelled' AND length(btrim(cancellation_reason))>0) OR (status<>'cancelled' AND cancellation_reason='')));
CREATE FUNCTION purchase_guard_transition() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.status<>'draft' OR NEW.status NOT IN ('released','cancelled') OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'invalid_purchase_transition'; END IF;
 IF (to_jsonb(NEW)-ARRAY['status','version','cancellation_reason']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['status','version','cancellation_reason']) THEN RAISE EXCEPTION 'immutable_purchase'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER purchase_guard_transition BEFORE UPDATE ON purchase_orders FOR EACH ROW EXECUTE FUNCTION purchase_guard_transition();
