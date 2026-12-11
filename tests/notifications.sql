-- Run on disposable migrated PostgreSQL. All fixtures rolled back.
BEGIN;
CREATE ROLE neko_notice_test NOLOGIN NOSUPERUSER NOBYPASSRLS;
GRANT USAGE ON SCHEMA public TO neko_notice_test;
GRANT SELECT, INSERT ON neko_notifications TO neko_notice_test;
GRANT UPDATE(read_at) ON neko_notifications TO neko_notice_test;
INSERT INTO neko_notifications(tenant,recipient,event_id,template) VALUES
 ('notice-a','alice','evt','customer_created'),('notice-a','bob','evt','customer_created'),('notice-b','alice','evt','customer_created');
SET LOCAL ROLE neko_notice_test;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM neko_notifications) THEN RAISE EXCEPTION 'missing tenant leaked'; END IF;
END $$;
SELECT set_config('neko.tenant_id','notice-a',true);
INSERT INTO neko_notifications(tenant,recipient,event_id,template) VALUES ('notice-a','alice','evt','customer_created') ON CONFLICT DO NOTHING;
UPDATE neko_notifications SET read_at=now() WHERE tenant='notice-a' AND recipient='alice' AND event_id='evt' AND read_at IS NULL;
DO $$ BEGIN
 IF (SELECT count(*) FROM neko_notifications) <> 2 THEN RAISE EXCEPTION 'tenant isolation or idempotency failed'; END IF;
 IF EXISTS(SELECT 1 FROM neko_notifications WHERE recipient='bob' AND read_at IS NOT NULL) THEN RAISE EXCEPTION 'recipient isolation failed'; END IF;
 BEGIN
  INSERT INTO neko_notifications(tenant,recipient,event_id,template) VALUES ('notice-b','alice','forbidden','customer_created');
  RAISE EXCEPTION 'cross-tenant insert succeeded';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $$;
ROLLBACK;
