ALTER TABLE neko_outbox ADD UNIQUE(tenant,id);
CREATE TABLE inventory_receipt_targets (
 tenant TEXT NOT NULL, receipt_id TEXT NOT NULL, warehouse_id TEXT NOT NULL, location_id TEXT NOT NULL,
 event_id TEXT NOT NULL, actor TEXT NOT NULL CHECK(length(actor)>0), correlation TEXT NOT NULL CHECK(length(correlation)>0),
 PRIMARY KEY(tenant,receipt_id), UNIQUE(tenant,receipt_id,warehouse_id,location_id), UNIQUE(tenant,event_id),
 FOREIGN KEY(tenant,event_id) REFERENCES neko_outbox(tenant,id) DEFERRABLE INITIALLY DEFERRED,
 FOREIGN KEY(tenant,receipt_id) REFERENCES purchase_receipts(tenant,id),
 FOREIGN KEY(tenant,warehouse_id,location_id) REFERENCES inventory_locations(tenant,warehouse_id,id)
);
ALTER TABLE inventory_receipt_targets ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON inventory_receipt_targets USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
ALTER TABLE inventory_movements ADD COLUMN receipt_id TEXT, ADD COLUMN receipt_line INTEGER;
ALTER TABLE inventory_movements ADD CONSTRAINT inventory_receipt_pair CHECK ((receipt_id IS NULL AND receipt_line IS NULL) OR (receipt_id IS NOT NULL AND receipt_line IS NOT NULL AND quantity>0));
ALTER TABLE inventory_movements ADD FOREIGN KEY(tenant,receipt_id,receipt_line) REFERENCES purchase_receipt_lines(tenant,receipt_id,line_no);
ALTER TABLE inventory_movements ADD FOREIGN KEY(tenant,receipt_id,warehouse_id,location_id) REFERENCES inventory_receipt_targets(tenant,receipt_id,warehouse_id,location_id);
CREATE UNIQUE INDEX inventory_receipt_once ON inventory_movements(tenant,receipt_id,receipt_line) WHERE receipt_id IS NOT NULL;
CREATE TRIGGER inventory_receipt_target_immutable BEFORE UPDATE OR DELETE ON inventory_receipt_targets FOR EACH ROW EXECUTE FUNCTION inventory_reject_mutation();

-- A linked movement must match the confirmed document's exact quantity and snapshots.
CREATE FUNCTION inventory_receipt_source_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.receipt_id IS NOT NULL AND NOT EXISTS (
  SELECT 1 FROM purchase_receipt_lines r
  JOIN purchase_receipts h ON h.tenant=r.tenant AND h.id=r.receipt_id AND h.order_id=r.order_id
  JOIN purchase_order_lines o ON o.tenant=r.tenant AND o.order_id=r.order_id AND o.line_no=r.line_no
  WHERE r.tenant=NEW.tenant AND r.receipt_id=NEW.receipt_id AND r.line_no=NEW.receipt_line
    AND h.status='posted' AND r.quantity=NEW.quantity AND o.product=NEW.product
    AND o.product_name=NEW.product_name AND o.unit=NEW.unit
 ) THEN RAISE EXCEPTION 'invalid_inventory_receipt_source' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER inventory_receipt_source_guard BEFORE INSERT ON inventory_movements FOR EACH ROW EXECUTE FUNCTION inventory_receipt_source_guard();

-- Do not allow late receipt lines after confirmation, including direct runtime SQL.
CREATE FUNCTION inventory_receipt_line_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE receipt_state TEXT;
BEGIN
 SELECT status INTO receipt_state FROM purchase_receipts WHERE tenant=NEW.tenant AND id=NEW.receipt_id AND order_id=NEW.order_id FOR UPDATE;
 IF receipt_state IS DISTINCT FROM 'draft' THEN RAISE EXCEPTION 'receipt_not_draft' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER inventory_receipt_line_guard BEFORE INSERT ON purchase_receipt_lines FOR EACH ROW EXECUTE FUNCTION inventory_receipt_line_guard();
CREATE TRIGGER inventory_receipt_line_immutable BEFORE UPDATE OR DELETE ON purchase_receipt_lines FOR EACH ROW EXECUTE FUNCTION inventory_reject_mutation();

-- Existing posted rows are untouched. All new posted transitions need a destination.
CREATE FUNCTION inventory_receipt_confirmation_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status='posted' AND NOT EXISTS (SELECT 1 FROM inventory_receipt_targets t WHERE t.tenant=NEW.tenant AND t.receipt_id=NEW.id) THEN
  RAISE EXCEPTION 'receipt_target_required' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER inventory_receipt_confirmation_guard BEFORE UPDATE ON purchase_receipts FOR EACH ROW EXECUTE FUNCTION inventory_receipt_confirmation_guard();

-- A destination may only be attached to a draft, in the order's organization.
CREATE FUNCTION inventory_receipt_target_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 PERFORM 1 FROM purchase_receipts h
 JOIN purchase_orders o ON o.tenant=h.tenant AND o.id=h.order_id
 JOIN inventory_warehouses w ON w.tenant=h.tenant AND w.id=NEW.warehouse_id
 JOIN inventory_locations l ON l.tenant=w.tenant AND l.warehouse_id=w.id AND l.id=NEW.location_id
 WHERE h.tenant=NEW.tenant AND h.id=NEW.receipt_id AND h.status='draft'
   AND o.status='released' AND o.organization=w.organization
   AND w.status='active' AND l.status='active' AND l.kind<>'zone'
 FOR UPDATE OF h;
 IF NOT FOUND THEN RAISE EXCEPTION 'invalid_inventory_receipt_target' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER inventory_receipt_target_guard BEFORE INSERT ON inventory_receipt_targets FOR EACH ROW EXECUTE FUNCTION inventory_receipt_target_guard();

-- Validate the completed transition and exact event at commit, not before append.
CREATE FUNCTION inventory_receipt_event_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NOT EXISTS (
  SELECT 1 FROM purchase_receipts h JOIN neko_outbox e ON e.tenant=h.tenant AND e.id=NEW.event_id
  WHERE h.tenant=NEW.tenant AND h.id=NEW.receipt_id AND h.status='posted'
    AND e.event_type='purchase.receipt.posted.v1' AND e.payload->>'inventory'='v1'
    AND e.payload->>'id'=h.id AND e.payload->>'orderId'=h.order_id
 ) THEN RAISE EXCEPTION 'invalid_inventory_receipt_event' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE CONSTRAINT TRIGGER inventory_receipt_event_guard AFTER INSERT ON inventory_receipt_targets
 DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION inventory_receipt_event_guard();
