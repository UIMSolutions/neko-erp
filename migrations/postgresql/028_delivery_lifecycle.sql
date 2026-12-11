-- Legacy records retain allocated quantities, but do not imply shipment.
ALTER TABLE sales_deliveries ADD COLUMN status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','released','shipped','cancelled'));
ALTER TABLE sales_deliveries ADD COLUMN version BIGINT NOT NULL DEFAULT 1 CHECK(version>0);
ALTER TABLE sales_deliveries ADD COLUMN cancellation_reason TEXT NOT NULL DEFAULT '' CHECK(octet_length(cancellation_reason)<=500 AND ((status='cancelled' AND length(btrim(cancellation_reason))>0) OR (status<>'cancelled' AND cancellation_reason='')));
CREATE FUNCTION delivery_guard_transition() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.version<>OLD.version+1 OR NOT ((OLD.status='draft' AND NEW.status IN ('released','cancelled')) OR (OLD.status='released' AND NEW.status IN ('shipped','cancelled'))) THEN
  RAISE EXCEPTION 'invalid_delivery_transition';
 END IF;
 IF NEW.tenant<>OLD.tenant OR NEW.id<>OLD.id OR NEW.order_id<>OLD.order_id OR NEW.number<>OLD.number OR NEW.created<>OLD.created OR NEW.shipping_address<>OLD.shipping_address THEN RAISE EXCEPTION 'immutable_delivery'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER delivery_guard_transition BEFORE UPDATE ON sales_deliveries FOR EACH ROW EXECUTE FUNCTION delivery_guard_transition();
