"""Exercise the actual consistency query on a portable SQLite model (3.39+)."""
import pathlib, sqlite3
root = pathlib.Path(__file__).resolve().parents[1]
query = (root / 'scripts/inventory-consistency.sql').read_text()
db = sqlite3.connect(':memory:')
db.execute('CREATE TABLE inventory_movements(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER,id TEXT,delivery_id TEXT,delivery_line INTEGER)')
db.execute('CREATE TABLE inventory_balance_guard(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER,reserved INTEGER DEFAULT 0)')
db.execute('CREATE TABLE inventory_delivery_reservations(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER,delivery_id TEXT,line_no INTEGER,state TEXT)')
def add(table, tenant, product, quantity):
    db.execute(f'INSERT INTO {table}(tenant,warehouse_id,location_id,product,quantity) VALUES (?, ?, ?, ?, ?)', (tenant, 'w', 'l', product, quantity))
def count():
    return db.execute(query).fetchone()[0]
assert count() == 0
for tenant in ('a', 'b'):
    add('inventory_movements', tenant, 'p', 10)
    add('inventory_movements', tenant, 'p', -10 if tenant == 'a' else -3)
    add('inventory_balance_guard', tenant, 'p', 0 if tenant == 'a' else 7)
assert count() == 0
add('inventory_movements', 'a', 'missing', 4)
add('inventory_balance_guard', 'b', 'orphan', 0)
db.execute("UPDATE inventory_balance_guard SET quantity=8 WHERE tenant='b' AND product='p'")
assert count() == 3
add('inventory_movements', 'a', 'negative', -2)
add('inventory_balance_guard', 'a', 'negative', -2)
assert count() == 5 # negative physical stock also violates reserved bounds
print('inventory consistency: actual query, zero balances, tenant isolation, missing/orphan rows and drift passed')
