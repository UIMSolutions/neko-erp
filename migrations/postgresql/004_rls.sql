-- Owner bypass remains for migrations; use a separate non-owner runtime role.
-- NULLIF prevents unset/reset GUC from matching empty tenant records.
DO $$
DECLARE tab text;
BEGIN
 FOREACH tab IN ARRAY ARRAY['crm_customers','audit_events','neko_outbox','neko_event_receipts','neko_module_disabled'] LOOP
  EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY',tab);
  EXECUTE format('CREATE POLICY tenant_scope ON %I USING (tenant = nullif(current_setting(''neko.tenant_id'',true),'''')) WITH CHECK (tenant = nullif(current_setting(''neko.tenant_id'',true),''''))',tab);
 END LOOP;
END $$;
ALTER TABLE records ENABLE ROW LEVEL SECURITY;
CREATE POLICY record_scope ON records USING (
 (kind = 'tenant' AND tenant = '' AND current_setting('neko.tenant_id',true) = '@catalog') OR
 (kind <> 'tenant' AND tenant <> '' AND tenant = nullif(current_setting('neko.tenant_id',true),''))
) WITH CHECK (
 (kind = 'tenant' AND tenant = '' AND current_setting('neko.tenant_id',true) = '@catalog') OR
 (kind <> 'tenant' AND tenant <> '' AND tenant = nullif(current_setting('neko.tenant_id',true),''))
);
