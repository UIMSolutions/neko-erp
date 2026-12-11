"""Portable checks of actual insert and remaining quantity SQL; not a row-lock test."""
from sales_orders_sql import db,root,args
import re,sqlite3
for sql in (root/'migrations/postgresql/027_sales_deliveries.sql').read_text().split(';'):
 if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
db.create_function('octet_length',1,lambda s:len(s.encode('utf-8')))
db.create_function('btrim',1,lambda s:s.strip(' '))
for sql in (root/'migrations/postgresql/028_delivery_lifecycle.sql').read_text().split(';'):
 if 'ALTER TABLE sales_deliveries' in sql:db.execute(sql[sql.index('ALTER TABLE'):])
s=(root/'source/neko/sales/deliveries/postgres.d').read_text()
h=re.search(r'"(INSERT INTO sales_deliveries.*?)"',s)[1]
l=re.search(r'"(INSERT INTO sales_delivery_lines.*?)"',s)[1]
remaining=re.search(r'"(SELECT l.line_no,l.quantity,.*?)"',s)[1]
def available(tenant='a'):return db.execute(remaining,args(tenant,'o')).fetchone()[2]
assert available()==3
with db:
 db.execute(h,args('a','d','DN-1','o',2,'Shipping'))
 db.execute(l,args('a','d','o',1,2))
assert available()==1 and available('b')==3
for bad in [('a','d','o',1,1),('a','d','o',2,1),('b','d','o',1,1),('a','d','o',1,0)]:
 try:
  with db:db.execute(l,args(*bad))
 except sqlite3.IntegrityError:pass
 else:raise AssertionError(bad)
with db:
 db.execute(h,args('a','d2','DN-2','o',3,'Shipping'))
 db.execute(l,args('a','d2','o',1,1))
assert available()==0
try:
 with db:
  db.execute(h,args('a','d3','DN-3','o',4,'Shipping'))
  db.execute(l,args('a','d3','o',2,1))
except sqlite3.IntegrityError:pass
else:raise AssertionError('rollback')
assert db.execute("SELECT count(*) FROM sales_deliveries WHERE tenant='a'").fetchone()==(2,)
print('deliveries: partial quantities, tenant isolation, foreign keys, duplicate lines and rollback passed')

change=re.search(r'"(UPDATE sales_deliveries SET .*?)"',s)[1]
with db:
 assert db.execute(change,args('a','o','d','released','',1,'draft')).fetchone()==('d',)
 assert db.execute(change,args('a','o','d','cancelled','wrong version',1,'released')).fetchone() is None
 assert db.execute(change,args('a','o','d','cancelled','customer request',2,'released')).fetchone()==('d',)
assert available()==2 and available('b')==3
with db:
 assert db.execute(change,args('a','o','d2','released','',1,'draft')).fetchone()==('d2',)
 assert db.execute(change,args('a','o','d2','shipped','',2,'released')).fetchone()==('d2',)
assert available()==2
print('delivery lifecycle: CAS, cancellation restores allocation, shipped retains allocation passed')
