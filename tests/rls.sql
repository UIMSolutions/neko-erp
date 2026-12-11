-- Disposable database, run as owner/superuser after migration 004.
BEGIN;
CREATE ROLE neko_rls_test NOLOGIN NOSUPERUSER NOBYPASSRLS;
GRANT USAGE ON SCHEMA public TO neko_rls_test;
GRANT SELECT, INSERT ON crm_customers TO neko_rls_test;
INSERT INTO crm_customers VALUES ('rls-a','test','A','sales'),('rls-b','test','B','sales');
SET LOCAL ROLE neko_rls_test;
DO $$ BEGIN
 IF EXISTS (SELECT 1 FROM crm_customers) THEN RAISE EXCEPTION 'missing context leaked rows'; END IF;
END $$;
SELECT set_config('neko.tenant_id','rls-a',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM crm_customers) <> 1 THEN RAISE EXCEPTION 'RLS failed'; END IF;
 BEGIN
  INSERT INTO crm_customers VALUES ('rls-b','forbidden','X','sales');
  RAISE EXCEPTION 'cross tenant insert allowed';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $$;
SELECT set_config('neko.tenant_id','rls-b',true);
DO $$ BEGIN
 IF (SELECT name FROM crm_customers WHERE id='test') IS DISTINCT FROM 'B' THEN RAISE EXCEPTION 'context switch failed'; END IF;
END $$;
ROLLBACK;
