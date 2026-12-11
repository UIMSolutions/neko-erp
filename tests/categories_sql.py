"""Portable DML checks; PostgreSQL RLS and D runtime require CI."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
for file in ['014_products.sql','015_product_categories.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
s=(root/'source/neko/pim/categories/postgres.d').read_text()
create=re.search(r'"(INSERT INTO pim_categories.*?)"',s)[1]
assign=re.search(r'"(INSERT INTO pim_product_categories.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
for t in ['a','b']:db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','sales','goods','EA'))
assert db.execute(create,args('a','root','','Waren','Goods')).fetchone()==('root',)
assert db.execute(create,args('a','child','root','Schrauben','Bolts')).fetchone()==('child',)
assert db.execute(create,args('b','bad','root','Bad','Bad')).fetchone() is None
assert db.execute(create,args('a','self','self','Bad','Bad')).fetchone() is None
assert db.execute(assign,args('a','p','sales','child')).fetchone()==('child',)
assert db.execute(assign,args('a','p','sales','root')).fetchone()==('root',)
assert db.execute(assign,args('a','p','sales','child')).fetchone() is None
assert db.execute(assign,args('b','p','sales','child')).fetchone() is None
assert db.execute(assign,args('a','p','purchase','child')).fetchone() is None
assert db.execute('SELECT count(*) FROM pim_product_categories').fetchone()==(2,)
print('categories: parent existence, tenant FK, multiple assignments, scope and duplicate protection passed')
