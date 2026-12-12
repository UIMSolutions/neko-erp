"""Portable transaction model; PostgreSQL trigger execution requires native CI."""
import sqlite3
from pathlib import Path
s=Path('migrations/postgresql/044_inventory_shipments.sql').read_text()
assert 'CREATE UNIQUE INDEX inventory_delivery_once' in s
assert 'AFTER INSERT ON inventory_movements' in s
assert 'inventory_00_consume_shipment' in s
assert 'DEFERRABLE INITIALLY DEFERRED' in s
c=sqlite3.connect(':memory:')
c.executescript('''CREATE TABLE guard(q INTEGER,r INTEGER CHECK(r>=0 AND r<=q));
INSERT INTO guard VALUES(10,7);
CREATE TABLE reservations(line INTEGER PRIMARY KEY,q INTEGER,state TEXT);
INSERT INTO reservations VALUES(1,4,'active'),(2,3,'active');
CREATE TABLE ledger(line INTEGER PRIMARY KEY,q INTEGER CHECK(q<0));
CREATE TRIGGER consume AFTER INSERT ON ledger BEGIN
 SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM reservations WHERE line=NEW.line AND state='active' AND q=-NEW.q) THEN RAISE(ABORT,'invalid source') END;
 UPDATE reservations SET state='consumed' WHERE line=NEW.line;
 UPDATE guard SET r=r+NEW.q,q=q+NEW.q;
END;''')
try:
    with c:
        c.execute('INSERT INTO ledger VALUES(1,-4)')
        c.execute('INSERT INTO ledger VALUES(2,-4)')
except sqlite3.IntegrityError: pass
else: raise AssertionError('invalid source accepted')
assert c.execute('SELECT * FROM guard').fetchone()==(10,7)
assert c.execute('SELECT count(*) FROM ledger').fetchone()==(0,)
with c:
    c.execute('INSERT INTO ledger VALUES(1,-4),(2,-3)')
    c.execute('INSERT OR IGNORE INTO ledger VALUES(1,-4)')
assert c.execute('SELECT * FROM guard').fetchone()==(3,0)
assert c.execute("SELECT count(*) FROM reservations WHERE state='consumed'").fetchone()==(2,)
print('shipment portable model: rollback, exact quantity, replay and consumption passed')
