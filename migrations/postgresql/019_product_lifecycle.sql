ALTER TABLE pim_products ADD COLUMN status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive','archived'));
CREATE TABLE pim_product_history (
 tenant TEXT NOT NULL, product TEXT NOT NULL, version BIGINT NOT NULL,
 number TEXT NOT NULL, name TEXT NOT NULL, organization TEXT NOT NULL,
 kind TEXT NOT NULL, unit TEXT NOT NULL, status TEXT NOT NULL,
 changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 PRIMARY KEY(tenant,product,version), FOREIGN KEY(tenant,product) REFERENCES pim_products(tenant,id)
);
ALTER TABLE pim_product_history ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON pim_product_history USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE FUNCTION neko_product_history_capture() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='UPDATE' THEN
  IF NEW.version<>OLD.version+1 OR NEW.unit<>OLD.unit OR NEW.number<>OLD.number OR NEW.organization<>OLD.organization OR NEW.id<>OLD.id OR NEW.tenant<>OLD.tenant THEN RAISE EXCEPTION 'invalid product update'; END IF;
  IF OLD.status='archived' AND (NEW.name<>OLD.name OR NEW.kind<>OLD.kind) THEN RAISE EXCEPTION 'archived_read_only'; END IF;
  IF NEW.status<>OLD.status AND NOT ((OLD.status='active' AND NEW.status='inactive') OR (OLD.status='inactive' AND NEW.status IN ('active','archived')) OR (OLD.status='archived' AND NEW.status='inactive')) THEN RAISE EXCEPTION 'invalid product transition'; END IF;
 ELSE
  IF NEW.status<>'active' OR NEW.version<>1 THEN RAISE EXCEPTION 'invalid initial product state'; END IF;
 END IF;
 INSERT INTO pim_product_history(tenant,product,version,number,name,organization,kind,unit,status) VALUES(NEW.tenant,NEW.id,NEW.version,NEW.number,NEW.name,NEW.organization,NEW.kind,NEW.unit,NEW.status);
 RETURN NEW;
END; $$;
CREATE TRIGGER neko_product_history_trigger AFTER INSERT OR UPDATE ON pim_products FOR EACH ROW EXECUTE FUNCTION neko_product_history_capture();
INSERT INTO pim_product_history(tenant,product,version,number,name,organization,kind,unit,status) SELECT tenant,id,version,number,name,organization,kind,unit,status FROM pim_products;
