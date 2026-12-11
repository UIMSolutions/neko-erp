-- Disposable database after migration 006. Run as owner.
BEGIN;
CREATE ROLE neko_preferences_test NOLOGIN NOSUPERUSER NOBYPASSRLS;
GRANT USAGE ON SCHEMA public TO neko_preferences_test;
GRANT SELECT, INSERT, UPDATE ON neko_preferences TO neko_preferences_test;
INSERT INTO neko_preferences VALUES ('pref-a','admin','de','light',true),('pref-b','admin','en','dark',false);
SET LOCAL ROLE neko_preferences_test;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM neko_preferences) THEN RAISE EXCEPTION 'missing tenant leaked'; END IF;
END $$;
SELECT set_config('neko.tenant_id','pref-a',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM neko_preferences)<>1 THEN RAISE EXCEPTION 'tenant filter failed'; END IF;
 BEGIN
 INSERT INTO neko_preferences VALUES ('pref-b','other','de','light',true);
 RAISE EXCEPTION 'cross tenant insert allowed';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $$;
ROLLBACK;
