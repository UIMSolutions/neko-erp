-- Disposable database, owner connection, after migration 008.
BEGIN;
CREATE ROLE neko_detail_test NOLOGIN NOSUPERUSER NOBYPASSRLS;
GRANT USAGE ON SCHEMA public TO neko_detail_test;
GRANT SELECT, INSERT, UPDATE ON crm_partner_details TO neko_detail_test;
INSERT INTO crm_customers(tenant,id,name,organization) VALUES ('detail-a','p','A','sales'),('detail-b','p','B','sales');
INSERT INTO crm_partner_details(tenant,partner,id,kind,category,name,street,postal,city,country,email,phone,channel) VALUES
 ('detail-a','p','d','address','billing','','Street A','','Berlin','DE','','',''),
 ('detail-b','p','d','address','billing','','Street B','','Berlin','DE','','','');
SET LOCAL ROLE neko_detail_test;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM crm_partner_details) THEN RAISE EXCEPTION 'missing context leaked rows'; END IF;
END $$;
SELECT set_config('neko.tenant_id','detail-a',true);
DO $$ BEGIN
 IF (SELECT count(*) FROM crm_partner_details)<>1 THEN RAISE EXCEPTION 'detail RLS failed'; END IF;
 IF EXISTS(SELECT 1 FROM crm_partner_details WHERE tenant='detail-b') THEN RAISE EXCEPTION 'cross tenant read'; END IF;
 UPDATE crm_partner_details SET street='wrong' WHERE tenant='detail-b';
 IF FOUND THEN RAISE EXCEPTION 'cross tenant update'; END IF;
 BEGIN
  INSERT INTO crm_partner_details(tenant,partner,id,kind,category,name,street,postal,city,country,email,phone,channel) VALUES ('detail-b','p','x','address','billing','','Wrong','','Berlin','DE','','','');
  RAISE EXCEPTION 'cross tenant insert';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $$;
ROLLBACK;
