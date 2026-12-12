-- Outbound source is immutable and bound to the exact shipment event.
CREATE TABLE inventory_shipment_targets (
 tenant TEXT NOT NULL, delivery_id TEXT NOT NULL, event_id TEXT NOT NULL,
 actor TEXT NOT NULL CHECK(length(actor)>0), correlation TEXT NOT NULL CHECK(length(correlation)>0),
 PRIMARY KEY(tenant,delivery_id), UNIQUE(tenant,event_id),
 FOREIGN KEY(tenant,delivery_id) REFERENCES sales_deliveries(tenant,id),
 FOREIGN KEY(tenant,event_id) REFERENCES neko_outbox(tenant,id) DEFERRABLE INITIALLY DEFERRED
);
ALTER TABLE inventory_shipment_targets ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON inventory_shipment_targets USING(tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK(tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE TRIGGER inventory_shipment_target_immutable BEFORE UPDATE OR DELETE ON inventory_shipment_targets FOR EACH ROW EXECUTE FUNCTION inventory_reject_mutation();
ALTER TABLE inventory_movements ADD COLUMN delivery_id TEXT, ADD COLUMN delivery_line INTEGER;
ALTER TABLE inventory_movements ADD CONSTRAINT inventory_delivery_pair CHECK ((delivery_id IS NULL AND delivery_line IS NULL) OR (delivery_id IS NOT NULL AND delivery_line IS NOT NULL AND quantity<0 AND receipt_id IS NULL));
ALTER TABLE inventory_movements ADD FOREIGN KEY(tenant,delivery_id,delivery_line) REFERENCES inventory_delivery_reservations(tenant,delivery_id,line_no);
ALTER TABLE inventory_movements ADD FOREIGN KEY(tenant,delivery_id) REFERENCES inventory_shipment_targets(tenant,delivery_id);
CREATE UNIQUE INDEX inventory_delivery_once ON inventory_movements(tenant,delivery_id,delivery_line) WHERE delivery_id IS NOT NULL;
CREATE FUNCTION inventory_shipment_event_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM sales_deliveries h JOIN neko_outbox e ON e.tenant=h.tenant AND e.id=NEW.event_id WHERE h.tenant=NEW.tenant AND h.id=NEW.delivery_id AND h.status='shipped' AND e.event_type='sales.delivery.shipped.v1' AND e.payload->>'inventory'='v1' AND e.payload->>'id'=h.id AND e.payload->>'orderId'=h.order_id) THEN RAISE EXCEPTION 'invalid shipment event' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE CONSTRAINT TRIGGER inventory_shipment_event_guard AFTER INSERT ON inventory_shipment_targets DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION inventory_shipment_event_guard();
CREATE OR REPLACE FUNCTION inventory_delivery_lifecycle() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF NEW.tenant IS DISTINCT FROM nullif(current_setting('neko.tenant_id',true),'') THEN RAISE EXCEPTION 'inventory tenant mismatch'; END IF;
 IF NEW.status='cancelled' THEN
  UPDATE public.inventory_delivery_reservations SET state='released' WHERE tenant=NEW.tenant AND delivery_id=NEW.id AND state='active';
 ELSIF NEW.status='shipped' AND EXISTS (SELECT 1 FROM public.inventory_delivery_reservations WHERE tenant=NEW.tenant AND delivery_id=NEW.id AND state='active') AND NOT EXISTS (SELECT 1 FROM public.inventory_shipment_targets WHERE tenant=NEW.tenant AND delivery_id=NEW.id) THEN
  RAISE EXCEPTION 'shipment target required' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
-- Validate the source before insertion; consume only after successful insertion.
CREATE FUNCTION inventory_shipment_source_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF NEW.delivery_id IS NULL THEN RETURN NEW; END IF;
 IF NEW.tenant IS DISTINCT FROM nullif(current_setting('neko.tenant_id',true),'') THEN RAISE EXCEPTION 'inventory tenant mismatch'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.inventory_delivery_reservations r JOIN public.sales_deliveries h ON h.tenant=r.tenant AND h.id=r.delivery_id JOIN public.sales_delivery_lines d ON d.tenant=r.tenant AND d.delivery_id=r.delivery_id AND d.line_no=r.line_no JOIN public.sales_order_lines o ON o.tenant=d.tenant AND o.order_id=d.order_id AND o.line_no=d.line_no JOIN public.inventory_shipment_targets t ON t.tenant=r.tenant AND t.delivery_id=r.delivery_id WHERE r.tenant=NEW.tenant AND r.delivery_id=NEW.delivery_id AND r.line_no=NEW.delivery_line AND r.state='active' AND h.status='shipped' AND r.quantity=-NEW.quantity AND r.warehouse_id=NEW.warehouse_id AND r.location_id=NEW.location_id AND r.product=NEW.product AND o.product_name=NEW.product_name AND o.unit=NEW.unit) THEN RAISE EXCEPTION 'invalid shipment source' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION inventory_shipment_source_guard() FROM PUBLIC;
CREATE TRIGGER inventory_shipment_source_guard BEFORE INSERT ON inventory_movements FOR EACH ROW EXECUTE FUNCTION inventory_shipment_source_guard();
CREATE OR REPLACE FUNCTION inventory_apply_reservation() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE delta BIGINT;
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'reservation history is immutable' USING ERRCODE='23514'; END IF;
 IF NEW.tenant IS DISTINCT FROM nullif(current_setting('neko.tenant_id',true),'') THEN RAISE EXCEPTION 'inventory tenant mismatch'; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.state<>'active' THEN RAISE EXCEPTION 'reservation must start active' USING ERRCODE='23514'; END IF;
  PERFORM 1 FROM public.sales_delivery_lines d
   JOIN public.sales_deliveries h ON h.tenant=d.tenant AND h.id=d.delivery_id AND h.order_id=d.order_id
   JOIN public.sales_order_lines o ON o.tenant=d.tenant AND o.order_id=d.order_id AND o.line_no=d.line_no
   JOIN public.sales_orders s ON s.tenant=d.tenant AND s.id=d.order_id
   JOIN public.inventory_warehouses w ON w.tenant=d.tenant AND w.id=NEW.warehouse_id
   JOIN public.inventory_locations l ON l.tenant=w.tenant AND l.warehouse_id=w.id AND l.id=NEW.location_id
   WHERE d.tenant=NEW.tenant AND d.delivery_id=NEW.delivery_id AND d.line_no=NEW.line_no
    AND d.quantity=NEW.quantity AND o.product=NEW.product AND h.status='draft' AND s.status='released'
    AND s.organization=w.organization AND w.status='active' AND l.status='active' AND l.kind<>'zone'
   FOR UPDATE OF h;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_delivery_reservation' USING ERRCODE='23514'; END IF;
  delta:=NEW.quantity;
 ELSE
  IF ROW(NEW.tenant,NEW.delivery_id,NEW.line_no,NEW.warehouse_id,NEW.location_id,NEW.product,NEW.quantity)
     IS DISTINCT FROM ROW(OLD.tenant,OLD.delivery_id,OLD.line_no,OLD.warehouse_id,OLD.location_id,OLD.product,OLD.quantity)
     OR OLD.state<>'active' OR NEW.state NOT IN ('released','consumed') THEN
   RAISE EXCEPTION 'invalid_reservation_transition' USING ERRCODE='23514';
  END IF;
  -- Consumption requires an appended, validated shipment movement.
  IF NEW.state='consumed' AND NOT EXISTS (SELECT 1 FROM public.inventory_movements WHERE tenant=NEW.tenant AND delivery_id=NEW.delivery_id AND delivery_line=NEW.line_no) THEN RAISE EXCEPTION 'shipment movement required' USING ERRCODE='23514'; END IF;
  delta:=-OLD.quantity;
 END IF;
 UPDATE public.inventory_balance_guard SET reserved=reserved+delta
 WHERE tenant=NEW.tenant AND warehouse_id=NEW.warehouse_id AND location_id=NEW.location_id AND product=NEW.product;
 IF NOT FOUND THEN RAISE EXCEPTION 'reservation balance missing' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE FUNCTION inventory_consume_shipment() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF NEW.delivery_id IS NOT NULL THEN
  UPDATE public.inventory_delivery_reservations SET state='consumed' WHERE tenant=NEW.tenant AND delivery_id=NEW.delivery_id AND line_no=NEW.delivery_line AND state='active';
  IF NOT FOUND THEN RAISE EXCEPTION 'shipment reservation missing' USING ERRCODE='23514'; END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION inventory_consume_shipment() FROM PUBLIC;
-- PostgreSQL executes same-kind triggers in name order, before inventory_apply_movement.
CREATE TRIGGER inventory_00_consume_shipment AFTER INSERT ON inventory_movements FOR EACH ROW EXECUTE FUNCTION inventory_consume_shipment();
CREATE FUNCTION inventory_shipment_target_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM sales_deliveries h JOIN inventory_delivery_reservations r ON r.tenant=h.tenant AND r.delivery_id=h.id WHERE h.tenant=NEW.tenant AND h.id=NEW.delivery_id AND h.status='released' AND r.state='active') THEN RAISE EXCEPTION 'shipment target requires released reservation' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER inventory_shipment_target_guard BEFORE INSERT ON inventory_shipment_targets FOR EACH ROW EXECUTE FUNCTION inventory_shipment_target_guard();
