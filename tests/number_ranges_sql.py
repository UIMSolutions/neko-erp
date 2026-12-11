"""Portable DML checks; does not exercise PostgreSQL RLS or concurrent locks."""
import pathlib, re, sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
s=(root/'source/neko/numberranges/adapters/postgres.d').read_text()
q=re.search(r'"(INSERT INTO neko_number_ranges.*?RETURNING last_value)"',s)[1]
db=sqlite3.connect(':memory:')
db.execute('CREATE TABLE crm_customers(tenant TEXT,id TEXT,PRIMARY KEY(tenant,id))')
db.execute("INSERT INTO crm_customers VALUES('a','legacy')")
for sql in (root/'migrations/postgresql/011_number_ranges.sql').read_text().split(';'):
    if sql.strip().startswith(('CREATE TABLE','ALTER TABLE crm_customers','CREATE UNIQUE INDEX')): db.execute(sql)
db.commit()
def allocate(t,k='business_partner'): return db.execute(q,{"1":t,"2":k}).fetchone()[0]
assert allocate('a')==1
assert allocate('b')==1
assert allocate('a','sales_order')==1
assert allocate('a')==2
db.commit()
assert allocate('a')==3
db.rollback()
assert allocate('a')==3
assert db.execute("SELECT partner_number FROM crm_customers WHERE id='legacy'").fetchone()==('',)
db.execute("INSERT INTO crm_customers VALUES('a','new','BP-3')")
db.execute("INSERT INTO crm_customers VALUES('b','new','BP-3')")
try: db.execute("INSERT INTO crm_customers VALUES('a','duplicate','BP-3')")
except sqlite3.IntegrityError: pass
else: raise AssertionError('duplicate number accepted')
print('number ranges: tenant/key isolation, rollback, legacy data and uniqueness passed')
