"""Portable equivalent of balance guard and idempotency constraints; not a PG trigger test."""
import runpy, sqlite3
from pathlib import Path
f=runpy.run_path(str(Path(__file__).with_name('inventory_ledger_sql.py')))
db=f['db'];add=f['add'];balance=f['balance']
db.executescript('''ALTER TABLE inventory_movements ADD COLUMN request_actor TEXT;
ALTER TABLE inventory_movements ADD COLUMN request_key TEXT;
CREATE UNIQUE INDEX inventory_request_once ON inventory_movements(tenant,request_actor,request_key) WHERE request_key IS NOT NULL;
CREATE TABLE guard(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER CHECK(quantity>=0),PRIMARY KEY(tenant,warehouse_id,location_id,product));
INSERT INTO guard SELECT tenant,warehouse_id,location_id,product,SUM(quantity) FROM inventory_movements GROUP BY tenant,warehouse_id,location_id,product;
CREATE TRIGGER apply_movement AFTER INSERT ON inventory_movements BEGIN
 INSERT INTO guard VALUES(NEW.tenant,NEW.warehouse_id,NEW.location_id,NEW.product,0) ON CONFLICT DO NOTHING;
 UPDATE guard SET quantity=quantity+NEW.quantity WHERE tenant=NEW.tenant AND warehouse_id=NEW.warehouse_id AND location_id=NEW.location_id AND product=NEW.product;
END;
CREATE TRIGGER reject_update BEFORE UPDATE ON inventory_movements BEGIN SELECT RAISE(ABORT,'append only'); END;
CREATE TRIGGER reject_delete BEFORE DELETE ON inventory_movements BEGIN SELECT RAISE(ABORT,'append only'); END;''')
def rejected(fn):
 try:
  with db:fn()
 except sqlite3.IntegrityError:return
 raise AssertionError('unexpected success')
rejected(lambda:add('a','4',-71))
assert balance('a')==70
with db:add('a','4',-70)
assert balance('a')==0 and balance('b')==20
rejected(lambda:db.execute("DELETE FROM inventory_movements WHERE tenant='a'"))
rejected(lambda:db.execute("UPDATE inventory_movements SET quantity=1 WHERE tenant='a'"))
q='INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created,request_actor,request_key) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)'
def keyed(t,id,actor):db.execute(q,(t,id,'SM-'+id,'w','l','p','Bolt','EA',5,'test',1,actor,'k'))
with db:keyed('a','5','u');keyed('b','5','u');keyed('a','6','v')
rejected(lambda:keyed('a','7','u'))
assert balance('a')==10 and balance('b')==25
assert dict(db.execute('SELECT tenant,quantity FROM guard'))=={'a':10,'b':25}
print('inventory hardening: portable guard, append-only, actor/tenant idempotency and rollback passed')
