"""Portable DML checks; not PostgreSQL/RLS runtime validation."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.execute("CREATE TABLE crm_customers(tenant TEXT,id TEXT,organization TEXT,status TEXT,partner_role TEXT,PRIMARY KEY(tenant,id))")
for file in ['014_products.sql','017_product_suppliers.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
s=(root/'source/neko/pim/suppliers/postgres.d').read_text()
insert=re.search(r'"(INSERT INTO pim_suppliers.*?)"',s)[1];update=re.search(r'"(UPDATE pim_suppliers.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
for t in ['a','b']:
 db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','sales','goods','EA'))
 db.execute('INSERT INTO crm_customers VALUES(?,?,?,?,?)',(t,'c','purchase','active','supplier'))
a=('a','p','s','c','ABC',3,10,'sales','purchase')
assert db.execute(insert,args(*a)).fetchone()==('s',)
assert db.execute(insert,args('b',*a[1:])).fetchone()==('s',)
assert db.execute(insert,args(*a[:2],'s2',*a[3:])).fetchone() is None
assert db.execute(update,args(*a,1)).fetchone()==('s',)
assert db.execute(update,args(*a,1)).fetchone() is None
assert db.execute(update,args(*a[:-1],'wrong',2)).fetchone() is None
assert db.execute(update,args(*a[:7],'wrong',a[8],2)).fetchone() is None
db.execute("UPDATE crm_customers SET status='inactive' WHERE tenant='a'")
assert db.execute(update,args(*a,2)).fetchone() is None
db.execute("UPDATE crm_customers SET status='active',partner_role='customer' WHERE tenant='a'")
assert db.execute(update,args(*a,2)).fetchone() is None
assert db.execute('SELECT version FROM pim_suppliers WHERE tenant=?',('b',)).fetchone()==(1,)
print('suppliers: tenant isolation, duplicate link, both scopes, lifecycle, role and CAS passed')
