-- Only successful inserts affect the counter (including ON CONFLICT DO NOTHING).
DROP TRIGGER inventory_apply_reservation ON inventory_delivery_reservations;
CREATE TRIGGER inventory_apply_reservation AFTER INSERT OR UPDATE OR DELETE ON inventory_delivery_reservations FOR EACH ROW EXECUTE FUNCTION inventory_apply_reservation();
-- Cancellation and reservation release share the delivery transaction.
CREATE FUNCTION inventory_delivery_lifecycle() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF NEW.tenant IS DISTINCT FROM nullif(current_setting('neko.tenant_id',true),'') THEN RAISE EXCEPTION 'inventory tenant mismatch'; END IF;
 IF NEW.status='cancelled' THEN
  UPDATE public.inventory_delivery_reservations SET state='released' WHERE tenant=NEW.tenant AND delivery_id=NEW.id AND state='active';
 ELSIF NEW.status='shipped' AND EXISTS (SELECT 1 FROM public.inventory_delivery_reservations WHERE tenant=NEW.tenant AND delivery_id=NEW.id AND state='active') THEN
  RAISE EXCEPTION 'shipment integration not installed' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION inventory_delivery_lifecycle() FROM PUBLIC;
CREATE TRIGGER inventory_delivery_lifecycle AFTER UPDATE ON sales_deliveries FOR EACH ROW EXECUTE FUNCTION inventory_delivery_lifecycle();
-- A reservation may not be committed on a draft delivery; the release must be atomic.
CREATE FUNCTION inventory_require_released_delivery() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF NEW.tenant IS DISTINCT FROM nullif(current_setting('neko.tenant_id',true),'') THEN RAISE EXCEPTION 'inventory tenant mismatch'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.sales_deliveries WHERE tenant=NEW.tenant AND id=NEW.delivery_id AND status IN ('released','cancelled')) THEN
  RAISE EXCEPTION 'reservation requires delivery release' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION inventory_require_released_delivery() FROM PUBLIC;
CREATE CONSTRAINT TRIGGER inventory_require_released_delivery AFTER INSERT ON inventory_delivery_reservations DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION inventory_require_released_delivery();
