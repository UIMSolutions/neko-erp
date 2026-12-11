"""Portable SQL checks, not a PostgreSQL RLS or D runtime test."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
for file in ['014_products.sql','016_product_variants.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
s=(root/'source/neko/pim/variants/postgres.d').read_text()
insert=re.search(r'"(INSERT INTO pim_variants.*?)"',s)[1]
update=re.search(r'"(UPDATE pim_variants.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
for t in ['a','b']:db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','sales','goods','EA'))
a=('a','p','v','SKU-1','Red','red','M','sales')
assert db.execute(insert,args(*a)).fetchone()==('v',)
assert db.execute(insert,args('a','p','v2','SKU-1','Other','','','sales')).fetchone() is None
assert db.execute(insert,args('b',*a[1:])).fetchone()==('v',)
assert db.execute(insert,args('a','p','v2','SKU-2','Other','','','purchase')).fetchone() is None
assert db.execute(insert,args('a','missing','v2','SKU-2','Other','','','sales')).fetchone() is None
assert db.execute(update,args(*a,1)).fetchone()==('v',)
assert db.execute(update,args(*a,1)).fetchone() is None
assert db.execute(update,args(*a[:3],'SKU-2',*a[4:],2)).fetchone() is None
assert db.execute(update,args(*a[:-1],'purchase',2)).fetchone() is None
assert db.execute('SELECT version FROM pim_variants WHERE tenant=?',('b',)).fetchone()==(1,)
print('variants: tenant SKU uniqueness, parent scope, immutable SKU and CAS passed')
