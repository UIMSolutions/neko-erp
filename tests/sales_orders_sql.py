"""Portable SQL checks, not PostgreSQL RLS/locks or D execution."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON');db.create_function('octet_length',1,lambda v:len(v.encode('utf-8')),deterministic=True)
for file in ['001_initial.sql','014_products.sql','018_product_prices.sql','020_sales_orders.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE crm_customers','CREATE TABLE pim_','CREATE TABLE sales_','CREATE INDEX sales_')):db.execute(sql)
for sql in (root/"migrations/postgresql/025_sales_calculation.sql").read_text().split(";"):
 if sql.strip().startswith("ALTER TABLE sales_order_lines "):db.execute(sql)
for sql in (root/'migrations/postgresql/026_sales_addresses.sql').read_text().split(';'):
 if sql.strip().startswith('ALTER TABLE sales_orders '):db.execute(sql)
s=(root/'source/neko/sales/adapters/postgres.d').read_text()
header=re.search(r'"(INSERT INTO sales_orders.*?)"',s)[1]
line=re.search(r'"(INSERT INTO sales_order_lines.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
for t in ['a','b']:
 db.execute('INSERT INTO crm_customers VALUES(?,?,?,?)',(t,'c','Buyer','sales'))
 db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','sales','goods','EA'))
 db.execute('INSERT INTO pim_prices VALUES(?,?,?,?,?,?,?,?,?,?)',(t,'p','pr','sales','EUR',199,1,0,0,1))
db.commit()
h=('a','o','SO-1','sales','c','Buyer','EUR',1,597,'Issuer','Billing','Shipping')
l=('a','o',1,'p','ART-1','Bolt','EA','pr',3,199)
with db:
 db.execute(header,args(*h));db.execute(line,args(*l,"TEST",0,1900,1000))
assert db.execute('SELECT quantity*amount_minor FROM sales_order_lines').fetchone()==(597,)
with db:
 db.execute('UPDATE pim_prices SET amount_minor=299 WHERE tenant=?',('a',))
assert db.execute('SELECT amount_minor FROM sales_order_lines').fetchone()==(199,)
for invalid in [(*l[:2],2,*l[3:]),(*l[:2],21,*l[3:]),(*l[:8],0,l[9]),('b',*l[1:]),(*l[:7],'missing',*l[8:])]:
 try:
  with db:db.execute(line,args(*invalid,"TEST",0,1900,1000))
 except sqlite3.IntegrityError:pass
 else:raise AssertionError(invalid)
try:
 with db:
  db.execute(header,args('a','o2','SO-2',*h[3:]))
  db.execute(line,args('a','o2',1,*l[3:7],'missing',*l[8:],"TEST",0,1900,1000))
except sqlite3.IntegrityError:pass
else:raise AssertionError('rollback')
assert db.execute('SELECT count(*) FROM sales_orders').fetchone()==(1,)
with db:
 db.execute(header,args('b',*h[1:]));db.execute(line,args('b',*l[1:],"TEST",0,1900,1000))
assert db.execute('SELECT count(*) FROM sales_orders').fetchone()==(2,)
print('sales orders: snapshot, composite FKs, duplicate lines, quantity constraints, rollback and tenant numbering passed')
# Execute portable column additions and the actual compare-and-swap query.
for sql in (root/'migrations/postgresql/021_sales_lifecycle.sql').read_text().split(';')[:3]:db.execute(sql)
transition=re.search(r'"(UPDATE sales_orders SET status=.*?)"',s)[1]
assert db.execute('SELECT status,version FROM sales_orders WHERE tenant=\'a\'').fetchone()==('draft',1)
assert db.execute(transition,args('a','o','released','',1,'other')).fetchall()==[]
assert db.execute(transition,args('a','o','released','',1,'sales')).fetchall()==[('o',)]
assert db.execute(transition,args('a','o','cancelled','reason',1,'sales')).fetchall()==[]
assert db.execute(transition,args('a','o','cancelled','reason',2,'sales')).fetchall()==[]
assert db.execute('SELECT status,version FROM sales_orders WHERE tenant=\'b\'').fetchone()==('draft',1)
assert db.execute(transition,args('b','o','cancelled','reason',1,'sales')).fetchall()==[('o',)]
print('sales lifecycle: legacy defaults, scope, tenant isolation, CAS and terminal state passed')
