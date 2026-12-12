-- Reservation foundation. All competing stock operations serialize on the same balance row.
ALTER TABLE inventory_balance_guard ADD COLUMN reserved BIGINT NOT NULL DEFAULT 0;
ALTER TABLE inventory_balance_guard ADD CONSTRAINT inventory_reserved_bounds CHECK(reserved>=0 AND reserved<=quantity);
CREATE TABLE inventory_delivery_reservations (
 tenant TEXT NOT NULL, delivery_id TEXT NOT NULL, line_no INTEGER NOT NULL,
 warehouse_id TEXT NOT NULL, location_id TEXT NOT NULL, product TEXT NOT NULL,
 quantity BIGINT NOT NULL CHECK(quantity BETWEEN 1 AND 1000000),
 state TEXT NOT NULL DEFAULT 'active' CHECK(state IN ('active','released','consumed')),
 PRIMARY KEY(tenant,delivery_id,line_no),
 FOREIGN KEY(tenant,delivery_id,line_no) REFERENCES sales_delivery_lines(tenant,delivery_id,line_no),
 FOREIGN KEY(tenant,warehouse_id,location_id,product) REFERENCES inventory_balance_guard(tenant,warehouse_id,location_id,product)
);
ALTER TABLE inventory_delivery_reservations ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON inventory_delivery_reservations USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
REVOKE ALL ON inventory_delivery_reservations FROM PUBLIC;
CREATE FUNCTION inventory_apply_reservation() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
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
  -- Consumption is deliberately disabled until the atomic shipment consumer exists.
  IF NEW.state='consumed' THEN RAISE EXCEPTION 'shipment integration not installed' USING ERRCODE='23514'; END IF;
  delta:=-OLD.quantity;
 END IF;
 UPDATE public.inventory_balance_guard SET reserved=reserved+delta
 WHERE tenant=NEW.tenant AND warehouse_id=NEW.warehouse_id AND location_id=NEW.location_id AND product=NEW.product;
 IF NOT FOUND THEN RAISE EXCEPTION 'reservation balance missing' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION inventory_apply_reservation() FROM PUBLIC;
CREATE TRIGGER inventory_apply_reservation BEFORE INSERT OR UPDATE OR DELETE ON inventory_delivery_reservations FOR EACH ROW EXECUTE FUNCTION inventory_apply_reservation();
