"""Actual history SELECT, portable SQLite fixture; no D authorization/runtime test."""
from pathlib import Path
import runpy,re
f=runpy.run_path(str(Path(__file__).with_name('inventory_ledger_sql.py')))
db=f['db'];args=f['args'];add=f['add'];root=f['root']
db.execute('ALTER TABLE inventory_movements ADD COLUMN receipt_id TEXT')
db.execute('ALTER TABLE inventory_movements ADD COLUMN receipt_line INTEGER')
db.execute('ALTER TABLE inventory_movements ADD COLUMN delivery_id TEXT')
db.execute('ALTER TABLE inventory_movements ADD COLUMN delivery_line INTEGER')
s=(root/'source/neko/inventory/postgres.d').read_text()
query=re.search(r'"(SELECT m.id,m.number,m.product,m.product_name.*?LIMIT 100)"',s)[1]
with db:
 for i in range(3,120):add('a',f'{i:03}',1)
def page(tenant='a',product='',start=0,end=2,cid='',ctime=0):
 return db.execute(query,args(tenant,'w','l',product,start,end,cid,ctime)).fetchall()
a=page();assert len(a)==100
b=page(cid=a[-1][0],ctime=a[-1][7]);assert len(b)==19
assert len({r[0] for r in a+b})==119
assert [r[0] for r in a+b]==sorted([r[0] for r in a+b],reverse=True)
assert len(page('b'))==1 and not page(product='missing') and not page(start=2,end=3) and not page(end=1)
assert page(product='p')==a
assert page()[0][3]=='Bolt' and page()[0][9:]==('',0,'',0)
print('inventory history: actual SELECT, tenant, product, time bounds and keyset ties passed')
