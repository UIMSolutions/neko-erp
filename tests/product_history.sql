BEGIN;
INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('history-test','history-product','ART-test','Test','','goods','EA');
UPDATE pim_products SET status='inactive',version=2 WHERE tenant='history-test' AND id='history-product';
DO $$ BEGIN
 IF (SELECT count(*) FROM pim_product_history WHERE tenant='history-test' AND product='history-product')<>2 THEN RAISE EXCEPTION 'history missing'; END IF;
 BEGIN
  UPDATE pim_products SET unit='KG',version=3 WHERE tenant='history-test' AND id='history-product';
  RAISE EXCEPTION 'unit change permitted' USING ERRCODE='XX000';
 EXCEPTION WHEN raise_exception THEN NULL; END;
END $$;
UPDATE pim_products SET status='archived',version=3 WHERE tenant='history-test' AND id='history-product';
DO $$ BEGIN
 BEGIN
  UPDATE pim_products SET status='active',version=4 WHERE tenant='history-test' AND id='history-product';
  RAISE EXCEPTION 'invalid transition permitted' USING ERRCODE='XX000';
 EXCEPTION WHEN raise_exception THEN NULL; END;
 IF (SELECT count(*) FROM pim_product_history WHERE tenant='history-test' AND product='history-product')<>3 THEN RAISE EXCEPTION 'history count'; END IF;
END $$;
ROLLBACK;
