-- Run as migration owner on disposable database after runtime grants.
BEGIN;
SELECT set_config('neko.tenant_id','inventory-runtime-test',true);
INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('inventory-runtime-test','p','ART-test','Test','','goods','EA');
INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES('inventory-runtime-test','w','WH-test','Test','');
INSERT INTO inventory_locations(tenant,id,number,warehouse_id,name,kind) VALUES('inventory-runtime-test','l','LOC-test','w','Test','bin');
SET LOCAL ROLE neko_runtime;
SELECT id FROM inventory_warehouses WHERE tenant='inventory-runtime-test' AND id='w' FOR SHARE;
SELECT id FROM inventory_locations WHERE tenant='inventory-runtime-test' AND id='l' FOR UPDATE;
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM inventory_warehouses WHERE id='w') THEN RAISE EXCEPTION 'fixture invisible'; END IF;
 BEGIN
 UPDATE inventory_warehouses SET version=2 WHERE id='w';
 RAISE EXCEPTION 'warehouse mutation accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE '55000' THEN NULL; END;
 BEGIN
 UPDATE inventory_locations SET version=2 WHERE id='l';
 RAISE EXCEPTION 'location mutation accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN SQLSTATE '55000' THEN NULL; END;
 INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created)
 VALUES('inventory-runtime-test','m','SM-test','w','l','p','Test','EA',10,'test',1);
 BEGIN
 INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created)
 VALUES('inventory-runtime-test','m2','SM-test2','w','l','p','Test','EA',-11,'test',1);
 RAISE EXCEPTION 'negative accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
 PERFORM quantity FROM inventory_balance_guard;
 RAISE EXCEPTION 'guard exposed' USING ERRCODE='XX000';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('neko.tenant_id','inventory-runtime-other',true);
DO $$ BEGIN
 IF EXISTS (SELECT 1 FROM inventory_movements WHERE tenant='inventory-runtime-test') THEN RAISE EXCEPTION 'RLS leak'; END IF;
END $$;
RESET ROLE;
SELECT set_config('neko.tenant_id','inventory-runtime-test',true);
DO $$ BEGIN
 IF (SELECT quantity FROM inventory_balance_guard WHERE tenant='inventory-runtime-test') IS DISTINCT FROM 10::bigint THEN RAISE EXCEPTION 'guard mismatch'; END IF;
END $$;
ROLLBACK;
