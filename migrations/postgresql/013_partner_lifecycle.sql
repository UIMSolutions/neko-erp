ALTER TABLE crm_customers ADD COLUMN status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive','archived'));
CREATE TABLE crm_partner_history (
 tenant TEXT NOT NULL, partner TEXT NOT NULL, version BIGINT NOT NULL,
 name TEXT NOT NULL, partner_kind TEXT NOT NULL, partner_role TEXT NOT NULL,
 status TEXT NOT NULL, changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 PRIMARY KEY(tenant,partner,version),
 FOREIGN KEY(tenant,partner) REFERENCES crm_customers(tenant,id)
);
ALTER TABLE crm_partner_history ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON crm_partner_history USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
CREATE FUNCTION neko_partner_history_capture() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='UPDATE' THEN
   IF NEW.version <> OLD.version+1 THEN RAISE EXCEPTION 'invalid partner version'; END IF;
   IF OLD.status='archived' AND (NEW.name<>OLD.name OR NEW.partner_kind<>OLD.partner_kind OR NEW.partner_role<>OLD.partner_role) THEN RAISE EXCEPTION 'archived_read_only'; END IF;
   IF NEW.status <> OLD.status AND NOT ((OLD.status='active' AND NEW.status='inactive') OR (OLD.status='inactive' AND NEW.status IN ('active','archived')) OR (OLD.status='archived' AND NEW.status='inactive')) THEN RAISE EXCEPTION 'invalid partner transition'; END IF;
 END IF;
 INSERT INTO crm_partner_history(tenant,partner,version,name,partner_kind,partner_role,status) VALUES(NEW.tenant,NEW.id,NEW.version,NEW.name,NEW.partner_kind,NEW.partner_role,NEW.status);
 RETURN NEW;
END; $$;
CREATE TRIGGER neko_partner_history_trigger AFTER INSERT OR UPDATE ON crm_customers FOR EACH ROW EXECUTE FUNCTION neko_partner_history_capture();
INSERT INTO crm_partner_history(tenant,partner,version,name,partner_kind,partner_role,status) SELECT tenant,id,version,name,partner_kind,partner_role,status FROM crm_customers;
