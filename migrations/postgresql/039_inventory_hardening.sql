-- Run during a maintenance window, as the migration owner.
LOCK TABLE inventory_movements IN ACCESS EXCLUSIVE MODE;
ALTER TABLE inventory_movements ADD COLUMN request_actor TEXT;
ALTER TABLE inventory_movements ADD COLUMN request_key TEXT;
ALTER TABLE inventory_movements ADD CONSTRAINT inventory_request_pair CHECK (
 (request_actor IS NULL AND request_key IS NULL) OR
 (request_actor IS NOT NULL AND request_key IS NOT NULL AND octet_length(request_key) BETWEEN 1 AND 64));
CREATE UNIQUE INDEX inventory_request_once ON inventory_movements(tenant,request_actor,request_key) WHERE request_key IS NOT NULL;
CREATE TABLE inventory_balance_guard (
 tenant TEXT NOT NULL,warehouse_id TEXT NOT NULL,location_id TEXT NOT NULL,product TEXT NOT NULL,
 quantity BIGINT NOT NULL CHECK(quantity>=0),PRIMARY KEY(tenant,warehouse_id,location_id,product),
 FOREIGN KEY(tenant,warehouse_id,location_id) REFERENCES inventory_locations(tenant,warehouse_id,id),
 FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id)
);
INSERT INTO inventory_balance_guard SELECT tenant,warehouse_id,location_id,product,SUM(quantity) FROM inventory_movements GROUP BY tenant,warehouse_id,location_id,product;
ALTER TABLE inventory_balance_guard ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON inventory_balance_guard USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
REVOKE ALL ON inventory_balance_guard FROM PUBLIC;
CREATE FUNCTION inventory_apply_movement() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
BEGIN
 IF NEW.tenant IS DISTINCT FROM nullif(current_setting('neko.tenant_id',true),'') THEN RAISE EXCEPTION 'inventory tenant mismatch'; END IF;
 INSERT INTO public.inventory_balance_guard(tenant,warehouse_id,location_id,product,quantity)
 VALUES(NEW.tenant,NEW.warehouse_id,NEW.location_id,NEW.product,0) ON CONFLICT DO NOTHING;
 UPDATE public.inventory_balance_guard SET quantity=quantity+NEW.quantity
 WHERE tenant=NEW.tenant AND warehouse_id=NEW.warehouse_id AND location_id=NEW.location_id AND product=NEW.product;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION inventory_apply_movement() FROM PUBLIC;
CREATE TRIGGER inventory_apply_movement AFTER INSERT ON inventory_movements FOR EACH ROW EXECUTE FUNCTION inventory_apply_movement();
CREATE FUNCTION inventory_reject_mutation() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'inventory ledger is append-only'; END $$;
CREATE TRIGGER inventory_reject_mutation BEFORE UPDATE OR DELETE ON inventory_movements FOR EACH ROW EXECUTE FUNCTION inventory_reject_mutation();
