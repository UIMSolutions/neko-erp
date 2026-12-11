"""Portable adapter DML tests, not PostgreSQL or D runtime tests."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
for file in ['014_products.sql','018_product_prices.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
s=(root/'source/neko/pim/prices/postgres.d').read_text()
insert=re.search(r'"(INSERT INTO pim_prices.*?)"',s)[1];update=re.search(r'"(UPDATE pim_prices.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
for t in ['a','b']:
 db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','sales','goods','EA'))
a=('a','p','x','sales','EUR',1234,1,0,0,'sales')
assert db.execute(insert,args(*a)).fetchone()==('x',)
assert db.execute(insert,args('b',*a[1:])).fetchone()==('x',)
assert db.execute(insert,args(*a[:2],'y',*a[3:])).fetchone() is None
assert db.execute(insert,args(*a[:2],'y',*a[3:6],10,*a[7:])).fetchone()==('y',)
assert db.execute(update,args(*a,1)).fetchone()==('x',)
assert db.execute(update,args(*a,1)).fetchone() is None
assert db.execute(update,args(*a[:-1],'wrong',2)).fetchone() is None
assert db.execute(update,args(*a[:4],'CHF',*a[5:],2)).fetchone() is None
assert db.execute('SELECT version FROM pim_prices WHERE tenant=? AND id=?',('b','x')).fetchone()==(1,)
for column,value in [('amount_minor',-1),('currency','JPY'),('minimum',0),('ends',-1)]:
 try: db.execute(f'UPDATE pim_prices SET {column}=? WHERE tenant=\'a\' AND id=\'x\'',(value,))
 except sqlite3.IntegrityError: pass
 else: raise AssertionError(column)
print('prices: tenant isolation, tiers, duplicate key, scope, immutable keys, CAS and constraints passed')
