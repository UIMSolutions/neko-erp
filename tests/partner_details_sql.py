"""SQLite executes the portable DML extracted from the PostgreSQL adapter.
Not a substitute for PostgreSQL, RLS or HTTP runtime tests.
"""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.execute('CREATE TABLE crm_customers(tenant TEXT,id TEXT,organization TEXT,PRIMARY KEY(tenant,id))')
db.executemany('INSERT INTO crm_customers VALUES(?,?,?)',[('a','p','sales'),('b','p','sales'),('a','q','other')])
schema=(root/'migrations/postgresql/008_partner_details.sql').read_text().split('ALTER TABLE')[0];db.executescript(schema)
source=(root/'source/neko/crm/details/postgres.d').read_text()
queries=[re.search(r'"('+prefix+r'[^"\n]+)"',source)[1] for prefix in ('SELECT d.id','INSERT INTO crm_partner_details','UPDATE crm_partner_details')]
def run(i,args):return db.execute(queries[i],{str(n+1):v for n,v in enumerate(args)}).fetchall()
a=['a','p','d','address','billing','HQ','Main 1','12345','Berlin','DE','','','','sales']
assert run(1,a)==[('d',)]
assert run(0,['a','p','sales','address'])[0][-1]==1
assert not run(0,['b','p','sales','address'])
assert not run(0,['a','p','other','address'])
assert not run(1,['a','q','x',*a[3:]])
a[6]='Main 2';assert run(2,a+[1])==[('d',)]
assert not run(2,a+[1]);assert not run(2,['b',*a[1:]]+[2]);assert not run(2,[*a[:3],'contact',*a[4:]]+[2])
assert run(0,['a','p','sales','address'])[0][-1]==2
contact=['a','p','c','contact','sales','Ada','','','','','ada@example.test','123','email','sales']
assert run(1,contact)==[('c',)]
try:run(1,['a','p','bad',*contact[3:10],'','','email','sales'])
except sqlite3.IntegrityError:pass
else:raise AssertionError('missing channel constraint')
try:db.execute("UPDATE crm_partner_details SET partner='absent' WHERE id='d'")
except sqlite3.IntegrityError:pass
else:raise AssertionError('missing parent FK')
print('portable detail DML: parent scope, tenant, kind, CAS, FK and constraints passed')
