"""Portable actual DDL/SQL checks, not PostgreSQL locking or triggers."""
from purchase_orders_sql import db,root,args,header,line,h,l,reject
import re,sqlite3
with db:db.execute(line,args('b',*l[1:]))
for sql in (root/'migrations/postgresql/036_purchase_receipts.sql').read_text().split(';'):
 if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
 if 'ALTER TABLE purchase_receipts ADD COLUMN' in sql:db.execute(sql[sql.index('ALTER TABLE purchase_receipts ADD COLUMN'):])
s=(root/'source/neko/purchase/receipts/postgres.d').read_text()
head=re.search(r'"(INSERT INTO purchase_receipts.*?)"',s)[1];lines=re.search(r'"(INSERT INTO purchase_receipt_lines.*?)"',s)[1]
remaining=re.search(r'"(SELECT l.line_no,l.quantity,.*?)"',s)[1]
change=re.search(r'"(UPDATE purchase_receipts SET .*?)"',s)[1]
def qty(t='a'):
 r=db.execute(remaining,args(t,'o')).fetchone();return r[2],r[5]
assert qty()==(100,0)
with db:
 db.execute(head,args('a','g','GR-1','o',2));db.execute(lines,args('a','g','o',1,60))
assert qty()==(40,0) and qty('b')==(100,0)
for bad in [('a','g','o',1,1),('a','g','o',2,1),('b','g','o',1,1),('a','g','o',1,0)]:reject(lines,bad)
with db:
 db.execute(head,args('a','g2','GR-2','o',3));db.execute(lines,args('a','g2','o',1,40))
assert qty()==(0,0)
with db:
 assert db.execute(change,args('a','o','g','posted','',1,'draft')).fetchone()==('g',)
 assert db.execute(change,args('a','o','g','cancelled','wrong',1,'draft')).fetchone() is None
 assert db.execute(change,args('a','o','g2','cancelled','duplicate',1,'draft')).fetchone()==('g2',)
assert qty()==(40,60)
try:
 with db:
  db.execute(head,args('a','g3','GR-3','o',4));db.execute(lines,args('a','g3','o',2,1))
except sqlite3.IntegrityError:pass
else:raise AssertionError('rollback')
assert db.execute("SELECT count(*) FROM purchase_receipts WHERE id='g3'").fetchone()==(0,)
with db:
 db.execute(head,args('a','g4','GR-4','o',5));db.execute(lines,args('a','g4','o',1,40));db.execute(change,args('a','o','g4','posted','',1,'draft'))
assert qty()==(0,100) and qty('b')==(100,0)
print('goods receipts: reservations, confirmed quantities, cancellation, CAS, tenant keys and rollback passed')
