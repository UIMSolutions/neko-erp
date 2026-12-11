"""Portable adapter DML checks; no PostgreSQL or RLS runtime claim."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.execute('CREATE TABLE crm_customers(tenant TEXT,id TEXT,organization TEXT,PRIMARY KEY(tenant,id))')
db.executemany('INSERT INTO crm_customers VALUES(?,?,?)',[('a','p','sales'),('b','q','sales')])
db.executescript((root/'migrations/postgresql/010_partner_finance.sql').read_text().split('ALTER TABLE')[0])
s=(root/'source/neko/crm/finance/postgres.d').read_text()
queries=[re.search(r'"('+p+r'[^"\n]+)"',s)[1] for p in ('INSERT INTO crm_partner_finance','UPDATE crm_partner_finance')]
def run(i,a):return db.execute(queries[i],{str(n+1):v for n,v in enumerate(a)}).fetchall()
a=['a','p','id','bank','Test','DE89370400440532013000','',0,0,0,'sales']
assert run(0,a)==[(1,)];assert not run(0,a);assert not run(0,['b',*a[1:]]);assert not run(1,[*a[:-1],'other',1]);assert run(1,a+[1])==[(2,)];assert not run(1,a+[1]);assert not run(1,[*a[:3],'tax',*a[4:],2])
b=['a','p','terms','terms','Standard','transfer','',30,10,200,'sales'];assert run(0,b)==[(1,)]
try:run(0,[*b[:2],'bad',*b[3:8],31,200,'sales'])
except sqlite3.IntegrityError:pass
else:raise AssertionError('missing discount constraint')
print('financial master data: CAS, tenant, scope, kind and terms constraints passed')
