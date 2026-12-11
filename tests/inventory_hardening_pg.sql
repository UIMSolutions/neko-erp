BEGIN;
SELECT set_config('neko.tenant_id','stock-hardening-test',true);
INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('stock-hardening-test','p','ART-test','Test','','goods','EA');
INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES('stock-hardening-test','w','WH-test','Test','');
INSERT INTO inventory_locations(tenant,id,number,warehouse_id,name,kind) VALUES('stock-hardening-test','l','LOC-test','w','Test','bin');
INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created,request_actor,request_key) VALUES('stock-hardening-test','m1','SM-test1','w','l','p','Test','EA',10,'test',1,'u','k');
DO $$ BEGIN
 BEGIN
 INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created) VALUES('stock-hardening-test','m2','SM-test2','w','l','p','Test','EA',-11,'test',1);
 RAISE EXCEPTION 'negative accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
 INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created,request_actor,request_key) VALUES('stock-hardening-test','m3','SM-test3','w','l','p','Test','EA',10,'test',1,'u','k');
 RAISE EXCEPTION 'duplicate accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN unique_violation THEN NULL; END;
 BEGIN
 DELETE FROM inventory_movements WHERE tenant='stock-hardening-test';
 RAISE EXCEPTION 'delete accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN raise_exception THEN NULL; END;
 IF (SELECT quantity FROM inventory_balance_guard WHERE tenant='stock-hardening-test')<>10 THEN RAISE EXCEPTION 'guard mismatch'; END IF;
 IF (SELECT count(*) FROM inventory_movements WHERE tenant='stock-hardening-test')<>1 THEN RAISE EXCEPTION 'journal mismatch'; END IF;
END $$;
ROLLBACK;
