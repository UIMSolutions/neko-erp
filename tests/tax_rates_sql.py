import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:')
db.execute((root/'migrations/postgresql/024_tax_registry.sql').read_text().split(';')[0])
s=(root/'source/neko/money/taxes/postgres.d').read_text()
insert=re.search(r'"(INSERT INTO neko_tax_rates.*?)"',s)[1]
select=re.search(r'"(SELECT code,starts.*?)"',s)[1]
assert db.execute(insert,{str(i+1):v for i,v in enumerate(('a','TEST',0,700))}).fetchone()==('TEST',)
assert db.execute(insert,{str(i+1):v for i,v in enumerate(('a','TEST',100,1900))}).fetchone()==('TEST',)
assert db.execute(insert,{str(i+1):v for i,v in enumerate(('a','TEST',100,0))}).fetchone() is None
assert db.execute(insert,{str(i+1):v for i,v in enumerate(('b','TEST',100,0))}).fetchone()==('TEST',)
assert db.execute(select,{'1':'a'}).fetchall()==[('TEST',0,700),('TEST',100,1900)]
for row in [('a','BAD',-1,0),('a','BAD',0,10001),('a','',0,0)]:
 try: db.execute(insert,{str(i+1):v for i,v in enumerate(row)})
 except sqlite3.IntegrityError: pass
 else: raise AssertionError(row)
print('tax registry: effective starts, duplicate keys, tenant filters and constraints passed')
# Actual resolver used by both document repositories.
for adapter in ('adapters','quotations'):
 source=(root/f'source/neko/sales/{adapter}/postgres.d').read_text()
 resolve=re.search(r'"(SELECT starts,rate_bps FROM neko_tax_rates.*?)"',source)[1]
 for tenant,at,expected in [('a',99,(0,700)),('a',100,(100,1900)),('b',99,None),('b',100,(100,0))]:
  assert db.execute(resolve,{'1':tenant,'2':'TEST','3':at}).fetchone()==expected
print('document tax resolution: effective date and tenant isolation passed')
