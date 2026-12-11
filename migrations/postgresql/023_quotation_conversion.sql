ALTER TABLE sales_quotations ADD COLUMN status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','released','rejected','converted'));
ALTER TABLE sales_quotations ADD COLUMN version BIGINT NOT NULL DEFAULT 1 CHECK(version>0);
ALTER TABLE sales_orders ADD COLUMN quotation_id TEXT; 
ALTER TABLE sales_orders ADD CONSTRAINT order_quotation_fk FOREIGN KEY(tenant,quotation_id) REFERENCES sales_quotations(tenant,id);
CREATE UNIQUE INDEX sales_order_once_per_quote ON sales_orders(tenant,quotation_id) WHERE quotation_id IS NOT NULL;
CREATE FUNCTION quotation_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.version<>OLD.version+1 OR NOT ((OLD.status='draft' AND NEW.status='released') OR (OLD.status='released' AND NEW.status IN ('rejected','converted'))) THEN RAISE EXCEPTION 'invalid_quotation_transition'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER quotation_guard BEFORE UPDATE ON sales_quotations FOR EACH ROW EXECUTE FUNCTION quotation_guard();
