"""Portable constraint model; not a substitute for PostgreSQL trigger tests."""
import sqlite3
from pathlib import Path
migration=Path('migrations/postgresql/042_inventory_reservations.sql').read_text()
assert 'CHECK(reserved>=0 AND reserved<=quantity)' in migration
assert 'SET reserved=reserved+delta' in migration
assert 'shipment integration not installed' in migration
c=sqlite3.connect(':memory:')
c.execute('CREATE TABLE guard(quantity INTEGER NOT NULL, reserved INTEGER NOT NULL CHECK(reserved>=0 AND reserved<=quantity))')
c.execute('INSERT INTO guard VALUES(10,0)')
c.execute('UPDATE guard SET reserved=reserved+7')
def rejected(sql):
    try: c.execute(sql)
    except sqlite3.IntegrityError: return
    raise AssertionError(sql)
rejected('UPDATE guard SET reserved=reserved+4')
rejected('UPDATE guard SET quantity=quantity-4')
c.execute('UPDATE guard SET quantity=quantity-3')
c.execute('UPDATE guard SET reserved=reserved-7')
c.execute('UPDATE guard SET quantity=quantity-7')
rejected('UPDATE guard SET reserved=-1')
assert c.execute('SELECT * FROM guard').fetchone()==(0,0)
print('reservation foundation: portable bounds and release passed')
