-- Run against disposable migrated database. All changes rolled back.
BEGIN;
INSERT INTO neko_module_disabled VALUES ('test-a','crm');
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM neko_module_disabled WHERE tenant='test-b' AND module_id='crm') THEN RAISE EXCEPTION 'tenant isolation'; END IF;
END $$;
INSERT INTO neko_outbox(id,tenant,event_type,payload) VALUES ('test-event','test-a','crm.customer.created.v1','{}');
INSERT INTO neko_event_receipts(tenant,event_id,event_type) VALUES ('test-a','test-event','crm.customer.created.v1') ON CONFLICT DO NOTHING;
INSERT INTO neko_event_receipts(tenant,event_id,event_type) VALUES ('test-a','test-event','crm.customer.created.v1') ON CONFLICT DO NOTHING;
DO $$ BEGIN
 IF (SELECT count(*) FROM neko_event_receipts WHERE tenant='test-a' AND event_id='test-event') <> 1 THEN RAISE EXCEPTION 'duplicate receipt'; END IF;
END $$;
ROLLBACK;
