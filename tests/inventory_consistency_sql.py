"""Exercise the actual consistency query on a portable SQLite model (3.39+)."""
import pathlib, sqlite3
root = pathlib.Path(__file__).resolve().parents[1]
query = (root / 'scripts/inventory-consistency.sql').read_text()
db = sqlite3.connect(':memory:')
for table in ('inventory_movements', 'inventory_balance_guard'):
    db.execute(f'CREATE TABLE {table}(tenant TEXT,warehouse_id TEXT,location_id TEXT,product TEXT,quantity INTEGER)')
def add(table, tenant, product, quantity):
    db.execute(f'INSERT INTO {table} VALUES (?, ?, ?, ?, ?)', (tenant, 'w', 'l', product, quantity))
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
assert count() == 4
print('inventory consistency: actual query, zero balances, tenant isolation, missing/orphan rows and drift passed')
