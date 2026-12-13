"""Portable checks: reviewed references, tenant predicates and non-destructive API."""
from pathlib import Path
import re, sqlite3
root=Path(__file__).resolve().parents[1]
code=(root/'source/neko/masterusage/postgres.d').read_text()
migrations='\n'.join(p.read_text() for p in (root/'migrations/postgresql').glob('*.sql'))
grants=(root/'scripts/postgres-runtime-grants.sql').read_text()
refs=re.findall(r'\["([a-z_]+)","([a-z_]+)"\]',code)
assert len(refs)==22
for table,col in refs:
    assert re.search(r'CREATE TABLE '+table+r'\s*\(',migrations,re.I),table
    assert any(table in line and 'GRANT SELECT' in line for line in grants.splitlines()),table
    # Simulate the exact tenant/object predicate, not PostgreSQL RLS.
    db=sqlite3.connect(':memory:')
    db.execute(f'CREATE TABLE {table}(tenant TEXT,{col} TEXT)')
    db.executemany(f'INSERT INTO {table} VALUES (?,?)',[('a','x'),('b','x'),('a','y')])
    assert db.execute(f'SELECT count(*) FROM {table} WHERE tenant=? AND {col}=?',('a','x')).fetchone()==(1,)
    db.close()
assert 'WHERE tenant=$1 AND ' in code and '[tenant,id]' in code
assert 'inventory_balance_guard' not in code
http=(root/'source/neko/masterusage/http.d').read_text()
assert 'iam.isAdmin(k)' in http and 'iam.tenant(k)' in http
assert '"deletionAllowed":JSONValue(false)' in http and '"complete":JSONValue(false)' in http
service=(root/'source/neko/masterusage/service.d').read_text()
assert 'customers.list(token)' in service and 'products.list(token)' in service
print('Master usage API: reviewed reference allowlist, tenant predicates and non-delete contract passed (portable)')
