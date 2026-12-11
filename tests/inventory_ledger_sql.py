"""Portable actual ledger DDL and SQL; does not exercise PostgreSQL locks or RLS."""
from pathlib import Path
import sqlite3,re
root=Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON');db.create_function('octet_length',1,lambda s:len(s.encode()))
for file in ['014_products.sql','037_inventory_master.sql','038_inventory_ledger.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
s=(root/'source/neko/inventory/postgres.d').read_text()
ins=next(q for q in re.findall(r'"(INSERT INTO inventory_movements.*?)"',s) if "request_key" not in q)
sumq=re.search(r'"(SELECT COALESCE\(SUM\(quantity\),0\) FROM inventory_movements.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
def add(tenant,id,q,location='l',product='p',reason='test'):
 db.execute(ins,args(tenant,id,'SM-'+id,'w',location,product,'Bolt','EA',q,reason,1))
def balance(tenant):return db.execute(sumq,args(tenant,'w','l','p')).fetchone()[0]
with db:
 for t in ['a','b']:
  db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','org','goods','EA'))
  db.execute('INSERT INTO inventory_warehouses(tenant,id,number,name,organization) VALUES(?,?,?,?,?)',(t,'w','WH-1','Main','org'))
  db.execute('INSERT INTO inventory_locations(tenant,id,number,warehouse_id,name,kind) VALUES(?,?,?,?,?,?)',(t,'l','LOC-1','w','Bin','bin'))
 add('a','1',100);add('a','2',-30);add('b','1',20)
assert balance('a')==70 and balance('b')==20
for kwargs in [dict(q=0),dict(q=1000001),dict(q=1,location='missing'),dict(q=1,product='missing'),dict(q=1,reason='')]:
 try:
  with db:add('a','bad',**kwargs)
 except sqlite3.IntegrityError:pass
 else:raise AssertionError(kwargs)
try:
 with db:
  add('a','3',10)
  raise RuntimeError('rollback')
except RuntimeError:pass
assert balance('a')==70
# Adapter's arithmetic rule, not a concurrency test.
assert balance('a')-71<0 and balance('a')-70==0
print('inventory ledger: signed movements, tenant totals, FK, bounds and rollback passed')
