-- File metadata. Content lives in the file store; owner access is resolved by the application.
CREATE TABLE neko_files (
 tenant TEXT NOT NULL,id TEXT NOT NULL,
 owner_type TEXT NOT NULL CHECK(owner_type IN ('crm.partner','pim.product','sales.order','purchase.order')),
 owner_id TEXT NOT NULL,
 name TEXT NOT NULL CHECK(octet_length(name) BETWEEN 1 AND 200),
 media_type TEXT NOT NULL,
 size BIGINT NOT NULL CHECK(size>0),
 sha256 TEXT NOT NULL CHECK(length(sha256)=64),
 storage_key TEXT NOT NULL,
 scan_status TEXT NOT NULL CHECK(scan_status IN ('clean','infected','failed','not_scanned')),
 status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','deleted','purging')),
 legal_hold BOOLEAN NOT NULL DEFAULT false,
 created_by TEXT NOT NULL,created BIGINT NOT NULL CHECK(created>=0),
 deleted_at BIGINT NOT NULL DEFAULT 0 CHECK((status='active')=(deleted_at=0)),
 -- Set only when a mistaken upload was deleted despite a retention period.
 correction_reason TEXT NOT NULL DEFAULT '' CHECK(octet_length(correction_reason)<=500 AND (correction_reason='' OR status<>'active')),
 version BIGINT NOT NULL DEFAULT 1 CHECK(version>0),
 CHECK(NOT(legal_hold AND status='purging')),
 PRIMARY KEY(tenant,id),UNIQUE(storage_key)
);
CREATE INDEX neko_files_owner ON neko_files(tenant,owner_type,owner_id,created);
ALTER TABLE neko_files ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_scope ON neko_files USING (tenant=nullif(current_setting('neko.tenant_id',true),'')) WITH CHECK (tenant=nullif(current_setting('neko.tenant_id',true),''));
-- Identity and content reference are fixed; only lifecycle columns may change.
CREATE FUNCTION neko_files_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='DELETE' THEN
  IF OLD.status<>'purging' OR OLD.legal_hold THEN RAISE EXCEPTION 'file must be purging' USING ERRCODE='23514'; END IF;
  RETURN OLD;
 END IF;
 IF (to_jsonb(NEW)-ARRAY['scan_status','status','legal_hold','deleted_at','correction_reason','version']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['scan_status','status','legal_hold','deleted_at','correction_reason','version']) THEN RAISE EXCEPTION 'immutable_file' USING ERRCODE='23514'; END IF;
 IF NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'invalid_file_version' USING ERRCODE='23514'; END IF;
 IF NEW.status<>OLD.status AND NOT ((OLD.status='active' AND NEW.status='deleted') OR (OLD.status='deleted' AND NEW.status IN ('active','purging'))) THEN RAISE EXCEPTION 'invalid_file_transition' USING ERRCODE='23514'; END IF;
 IF OLD.legal_hold AND NEW.status<>OLD.status AND NEW.status<>'active' THEN RAISE EXCEPTION 'legal_hold' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER neko_files_guard BEFORE UPDATE OR DELETE ON neko_files FOR EACH ROW EXECUTE FUNCTION neko_files_guard();
