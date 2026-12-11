"""Portable SQL checks, not PostgreSQL/RLS runtime validation."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.execute('CREATE TABLE crm_customers(tenant TEXT,id TEXT,organization TEXT,PRIMARY KEY(tenant,id))')
db.executemany('INSERT INTO crm_customers VALUES(?,?,?)',[('a','p','sales'),('a','q','other'),('b','r','sales')])
db.executescript((root/'migrations/postgresql/009_partner_roles_links.sql').read_text().split('ALTER TABLE')[0])
s=(root/'source/neko/crm/relations/postgres.d').read_text()
queries=[re.search(r'"('+p+r'[^"\n]+)"',s)[1] for p in ('INSERT INTO crm_partner_roles','UPDATE crm_partner_roles','INSERT INTO crm_partner_links','UPDATE crm_partner_links')]
def run(i,a):return db.execute(queries[i],{str(n+1):v for n,v in enumerate(a)}).fetchall()
a=['a','p','customer',1,'sales'];assert run(0,a)==[(1,)];assert run(0,[*a[:2],'carrier',*a[3:]])==[(1,)];assert not run(0,a)
assert run(1,[*a[:3],0,'sales',1])==[(2,)];assert not run(1,a+[1])
b=['a','p','parent_company',1,'sales','q','other',10,20];assert run(2,b)==[(1,)];assert not run(2,b);assert not run(2,[*b[:5],'r','sales',10,20]);assert not run(2,[*b[:6],'sales',10,20]);assert run(3,[*b[:8],30,1])==[(2,)];assert not run(3,b+[1])
for bad in [[*b[:5],'p','sales',10,20],[*b[:8],9]]:
 try:run(2,bad)
 except sqlite3.IntegrityError:pass
 else:raise AssertionError('missing constraint')
print('partner roles and links: multiple roles, scope, FK, validity and CAS passed')
