"""Exercise the actual read-only consistency query using portable SQL fixtures."""
import sqlite3
from pathlib import Path
query = Path('scripts/inventory-consistency.sql').read_text()
c = sqlite3.connect(':memory:')
c.executescript('''
CREATE TABLE inventory_balance_guard(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER,reserved INTEGER);
CREATE TABLE inventory_movements(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER,id TEXT,delivery_id TEXT,delivery_line INTEGER);
CREATE TABLE inventory_delivery_reservations(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER,delivery_id TEXT,line_no INTEGER,state TEXT);
INSERT INTO inventory_balance_guard VALUES('a','w','l','p',10,4),('b','w','l','p',8,0);
INSERT INTO inventory_movements VALUES('a','w','l','p',10,'m1',NULL,NULL),('b','w','l','p',8,'m2',NULL,NULL);
INSERT INTO inventory_delivery_reservations VALUES('a','w','l','p',4,'d',1,'active');
''')
def count(): return c.execute(query).fetchone()[0]
assert count()==0
c.execute("UPDATE inventory_balance_guard SET reserved=3 WHERE tenant='a'")
assert count()==1
c.execute("UPDATE inventory_balance_guard SET reserved=4 WHERE tenant='a'")
c.execute("UPDATE inventory_delivery_reservations SET state='consumed'")
assert count()==2
c.execute("UPDATE inventory_balance_guard SET reserved=0,quantity=6 WHERE tenant='a'")
c.execute("INSERT INTO inventory_movements VALUES('a','w','l','p',-4,'m3','d',1)")
assert count()==0
c.execute("UPDATE inventory_movements SET delivery_id=NULL WHERE id='m3'")
assert count()==1
c.execute("UPDATE inventory_movements SET delivery_id='d' WHERE id='m3'")
c.execute("UPDATE inventory_delivery_reservations SET state='released'")
assert count()==1
print('Release consistency: tenant separation, reservation mismatch and shipment linkage passed')
