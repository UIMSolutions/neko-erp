ALTER TABLE sales_orders ADD COLUMN status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','released','cancelled'));
ALTER TABLE sales_orders ADD COLUMN version BIGINT NOT NULL DEFAULT 1 CHECK(version>0);
ALTER TABLE sales_orders ADD COLUMN cancellation_reason TEXT NOT NULL DEFAULT '' CHECK(length(cancellation_reason)<=500);
ALTER TABLE sales_orders ADD CONSTRAINT sales_cancellation_reason CHECK((status='cancelled' AND length(cancellation_reason)>0) OR (status<>'cancelled' AND cancellation_reason=''));
CREATE FUNCTION sales_guard_transition() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF OLD.status<>'draft' OR NEW.status NOT IN ('released','cancelled') OR NEW.version<>OLD.version+1 THEN
  RAISE EXCEPTION 'invalid_order_transition';
 END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER sales_guard_transition BEFORE UPDATE ON sales_orders FOR EACH ROW EXECUTE FUNCTION sales_guard_transition();
