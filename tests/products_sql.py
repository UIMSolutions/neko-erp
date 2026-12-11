"""Portable product SQL checks; PostgreSQL RLS and D runtime not exercised."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:')
for sql in (root/'migrations/postgresql/014_products.sql').read_text().split(';'):
    if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')): db.execute(sql)
db.execute((root/'migrations/postgresql/019_product_lifecycle.sql').read_text().split(';')[0])
s=(root/'source/neko/pim/adapters/postgres.d').read_text()
insert=re.search(r'"(INSERT INTO pim_products.*?)"',s)[1]
update=re.search(r'"(UPDATE pim_products.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
db.execute(insert,args('a','1','ART-1','Bolt','sales','goods','EA'))
db.execute(insert,args('b','1','ART-1','Bolt','sales','goods','EA'))
assert db.execute(update,args('a','1','purchase','Changed','goods','EA',1,'active')).fetchone() is None
assert db.execute(update,args('a','1','sales','Changed','goods','EA',1,'active')).fetchone()==(2,)
assert db.execute(update,args('a','1','sales','Stale','goods','EA',1,'active')).fetchone() is None
assert db.execute("SELECT name FROM pim_products WHERE tenant='b'").fetchone()==('Bolt',)
for row in [('a','2','ART-1','Duplicate','sales','goods','EA'),('a','2','ART-2','Bad','sales','bad','EA'),('a','2','ART-2','Bad','sales','goods','bad')]:
    try:db.execute(insert,args(*row))
    except sqlite3.IntegrityError:pass
    else:raise AssertionError(row)
print('products: tenant uniqueness, organization scope, CAS and constraints passed')

assert db.execute(update,args('a','1','sales','Changed','goods','KG',2,'active')).fetchone() is None
assert db.execute(update,args('a','1','sales','Changed','goods','EA',2,'inactive')).fetchone()==(3,)
assert db.execute("SELECT status FROM pim_products WHERE tenant='a'").fetchone()==('inactive',)
try: db.execute("UPDATE pim_products SET status='bad'")
except sqlite3.IntegrityError: pass
else: raise AssertionError('status constraint')
print('product lifecycle: default, status CAS, unit immutability and status constraint passed')
