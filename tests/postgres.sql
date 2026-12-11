-- Run against a disposable migrated database only, using psql -v ON_ERROR_STOP=1.
BEGIN;
INSERT INTO crm_customers VALUES ('test-a','test-id','A','sales'),('test-b','test-id','B','sales');
DO $$ BEGIN
 IF (SELECT count(*) FROM crm_customers WHERE tenant='test-a' AND organization='sales') <> 1 THEN RAISE EXCEPTION 'tenant filter failed'; END IF;
END $$;
INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES ('test-a','test','test','result','200','test',1);
DO $$ BEGIN
 BEGIN
  UPDATE audit_events SET actor='changed' WHERE correlation='test';
  RAISE EXCEPTION 'missing protection';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'append_only' THEN RAISE; END IF;
 END;
END $$;
ROLLBACK;
