ALTER TABLE purchase_supplier_quotes ADD UNIQUE(tenant,id,requisition_id,supplier,currency);
ALTER TABLE purchase_orders ADD COLUMN supplier_quote_id TEXT;
ALTER TABLE purchase_orders ADD COLUMN award_reason TEXT NOT NULL DEFAULT '';
ALTER TABLE purchase_orders ADD CONSTRAINT purchase_award_reason CHECK(octet_length(award_reason)<=500 AND ((supplier_quote_id IS NULL AND award_reason='') OR (supplier_quote_id IS NOT NULL AND requisition_id IS NOT NULL AND length(btrim(award_reason))>0)));
ALTER TABLE purchase_orders ADD CONSTRAINT purchase_award_source FOREIGN KEY(tenant,supplier_quote_id,requisition_id,supplier,currency) REFERENCES purchase_supplier_quotes(tenant,id,requisition_id,supplier,currency);
CREATE UNIQUE INDEX purchase_award_once ON purchase_orders(tenant,supplier_quote_id) WHERE supplier_quote_id IS NOT NULL;
ALTER TABLE purchase_order_lines ALTER COLUMN price_id DROP NOT NULL;
-- Award lines must match their source quotation; ordinary orders retain a PIM price reference.
CREATE FUNCTION purchase_guard_line_source() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE quote TEXT; req TEXT;
BEGIN
 SELECT supplier_quote_id,requisition_id INTO quote,req FROM purchase_orders WHERE tenant=NEW.tenant AND id=NEW.order_id;
 IF quote IS NULL THEN
  IF NEW.price_id IS NULL THEN RAISE EXCEPTION 'missing_purchase_price'; END IF;
 ELSE
  IF NEW.price_id IS NOT NULL OR NOT EXISTS (
   SELECT 1 FROM purchase_supplier_quote_lines q JOIN purchase_requisition_lines d ON d.tenant=q.tenant AND d.requisition_id=q.requisition_id AND d.line_no=q.line_no
   WHERE q.tenant=NEW.tenant AND q.quote_id=quote AND q.requisition_id=req AND q.line_no=NEW.line_no AND d.product=NEW.product AND d.unit=NEW.unit AND q.quantity=NEW.quantity AND q.amount_minor=NEW.amount_minor AND q.lead_days=NEW.lead_days
  ) THEN RAISE EXCEPTION 'invalid_award_line'; END IF;
 END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER purchase_guard_line_source BEFORE INSERT ON purchase_order_lines FOR EACH ROW EXECUTE FUNCTION purchase_guard_line_source();
