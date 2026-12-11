"""Actual reporting query on portable fixtures; not D authorization or PostgreSQL RLS."""
from goods_receipts_sql import db,root,args,head,lines,change
from supplier_quotes_sql import db as quotes
import re
# Merge the RFQ fixture tables into the receipt fixture (same tenant/product/supplier keys).
for name in ['purchase_requisitions','purchase_requisition_lines','purchase_rfqs','purchase_rfq_suppliers','purchase_supplier_quotes','purchase_supplier_quote_lines']:
 if not db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?",(name,)).fetchone():
  db.execute(quotes.execute('SELECT sql FROM sqlite_master WHERE type=\'table\' AND name=?',(name,)).fetchone()[0])
 for (sql,) in quotes.execute("SELECT sql FROM sqlite_master WHERE type='index' AND tbl_name=? AND sql IS NOT NULL",(name,)):
  db.execute(sql)
 for row in quotes.execute('SELECT * FROM '+name):
  if name=='purchase_requisitions':row=(*row[:2],'PR-2',*row[3:])
  db.execute('INSERT INTO '+name+' VALUES('+','.join('?' for _ in row)+')',row)
db.commit()
# Base fixture retains draft-only CHECK; emulate lifecycle schema for status changes.
db.execute('PRAGMA ignore_check_constraints=ON')
db.execute("UPDATE purchase_orders SET status='released' WHERE tenant='a'")
db.commit();db.execute('PRAGMA ignore_check_constraints=OFF')
q=re.search(r'"(SELECT \'order\'.*?)"',(root/'source/neko/purchase/reporting/postgres.d').read_text())[1]
def report(t):return db.execute(q,args(t)).fetchall()
def fulfillment():return next(r for r in report('a') if r[0]=='fulfillment')[6:9]
assert fulfillment()==(1,1,1)
assert {r[4] for r in report('a') if r[0]=='supplierquote'}=={'EUR','USD'}
assert {r[0] for r in report('a')}=={'order','requisition','rfq','supplierquote','receipt','fulfillment'}
assert {r[0] for r in report('b')}=={'order','requisition'}
assert next(r for r in report('a') if r[0]=='receipt')[11]=='o'
assert next(r for r in report('a') if r[0]=='supplierquote')[9:11]==('r','q')
with db:db.execute("UPDATE purchase_receipts SET status='draft' WHERE id='g4' AND tenant='a'")
assert fulfillment()==(1,0,1)
with db:db.execute("UPDATE purchase_receipts SET status='cancelled', cancellation_reason='test' WHERE id='g4' AND tenant='a'")
assert fulfillment()==(0,0,1)
with db:db.execute("UPDATE purchase_receipts SET status='draft' WHERE id='g' AND tenant='a'")
assert fulfillment()==(0,0,0)
print('purchase reporting: tenant isolation, parent references, currencies and receipt states passed')
