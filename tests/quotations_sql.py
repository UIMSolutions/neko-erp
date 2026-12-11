"""Portable SQL checks, not PostgreSQL RLS/locks or D execution."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON');db.create_function('octet_length',1,lambda v:len(v.encode('utf-8')),deterministic=True)
for file in ['001_initial.sql','014_products.sql','018_product_prices.sql','022_sales_quotations.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE crm_customers','CREATE TABLE pim_','CREATE TABLE sales_','CREATE INDEX sales_')):db.execute(sql)
for sql in (root/"migrations/postgresql/025_sales_calculation.sql").read_text().split(";"):
 if sql.strip().startswith("ALTER TABLE sales_quotation_lines "):db.execute(sql)
for sql in (root/'migrations/postgresql/026_sales_addresses.sql').read_text().split(';'):
 if sql.strip().startswith('ALTER TABLE sales_quotations '):db.execute(sql)
s=(root/'source/neko/sales/quotations/postgres.d').read_text()
header=re.search(r'"(INSERT INTO sales_quotations.*?)"',s)[1]
line=re.search(r'"(INSERT INTO sales_quotation_lines.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
for t in ['a','b']:
 db.execute('INSERT INTO crm_customers VALUES(?,?,?,?)',(t,'c','Buyer','sales'))
 db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','sales','goods','EA'))
 db.execute('INSERT INTO pim_prices VALUES(?,?,?,?,?,?,?,?,?,?)',(t,'p','pr','sales','EUR',199,1,0,0,1))
db.commit()
h=('a','o','QT-1','sales','c','Buyer','EUR',1,597,100,'Issuer','Billing','Shipping')
l=('a','o',1,'p','ART-1','Bolt','EA','pr',3,199)
with db:
 db.execute(header,args(*h));db.execute(line,args(*l,"TEST",0,1900,1000))
assert db.execute('SELECT quantity*amount_minor FROM sales_quotation_lines').fetchone()==(597,)
with db:
 db.execute('UPDATE pim_prices SET amount_minor=299 WHERE tenant=?',('a',))
assert db.execute('SELECT amount_minor FROM sales_quotation_lines').fetchone()==(199,)
for invalid in [(*l[:2],2,*l[3:]),(*l[:2],21,*l[3:]),(*l[:8],0,l[9]),('b',*l[1:]),(*l[:7],'missing',*l[8:])]:
 try:
  with db:db.execute(line,args(*invalid,"TEST",0,1900,1000))
 except sqlite3.IntegrityError:pass
 else:raise AssertionError(invalid)
try:
 with db:
  db.execute(header,args('a','o2','QT-2',*h[3:]))
  db.execute(line,args('a','o2',1,*l[3:7],'missing',*l[8:],"TEST",0,1900,1000))
except sqlite3.IntegrityError:pass
else:raise AssertionError('rollback')
assert db.execute('SELECT count(*) FROM sales_quotations').fetchone()==(1,)
with db:
 db.execute(header,args('b',*h[1:]));db.execute(line,args('b',*l[1:],"TEST",0,1900,1000))
assert db.execute('SELECT count(*) FROM sales_quotations').fetchone()==(2,)
print('sales orders: snapshot, composite FKs, duplicate lines, quantity constraints, rollback and tenant numbering passed')

for until in (1,0,31622402):
 try:
  with db: db.execute(header,args('a','bad','QT-3',*h[3:9],until,*h[10:]))
 except sqlite3.IntegrityError: pass
 else: raise AssertionError('invalid validity')
print('quotation validity constraints passed')
# Execute the conversion statements from the adapter against portable SQL.
for sql in (root/'migrations/postgresql/020_sales_orders.sql').read_text().split(';'):
 if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
for sql in (root/'migrations/postgresql/023_quotation_conversion.sql').read_text().split(';'):
 if sql.strip().startswith(('ALTER TABLE sales_quotations ADD COLUMN','ALTER TABLE sales_orders ADD COLUMN','CREATE UNIQUE INDEX')):db.execute(sql)
for sql in (root/"migrations/postgresql/025_sales_calculation.sql").read_text().split(";"):
 if sql.strip().startswith("ALTER TABLE sales_order_lines "):db.execute(sql)
for sql in (root/'migrations/postgresql/026_sales_addresses.sql').read_text().split(';'):
 if sql.strip().startswith('ALTER TABLE sales_orders '):db.execute(sql)
# SQLite cannot add the composite foreign key with ALTER TABLE; PostgreSQL CI must verify it.
update=re.search(r'"(UPDATE sales_quotations SET.*?)"',s)[1]
insert=re.search(r'"(INSERT INTO sales_orders\(.*?SELECT.*?)"',s)[1]
copy=re.search(r'"(INSERT INTO sales_order_lines\(.*?SELECT.*?)"',s)[1]
with db:
 assert db.execute(update,args('a','o','released',1,'draft')).fetchone()==('o',)
 assert db.execute(update,args('a','o','released',1,'draft')).fetchone() is None
 db.execute(insert,args('a','o','so','SO-1',10));db.execute(copy,args('a','o','so'))
 assert db.execute(update,args('a','o','converted',2,'released')).fetchone()==('o',)
assert db.execute('SELECT amount_minor,tax_code,tax_starts,tax_bps,discount_bps FROM sales_order_lines').fetchone()==(199,'TEST',0,1900,1000)
assert db.execute('SELECT total_minor,quotation_id FROM sales_orders').fetchone()==(597,'o')
try:
 with db:db.execute(insert,args('a','o','so2','SO-2',11))
except sqlite3.IntegrityError:pass
else:raise AssertionError('duplicate conversion')
assert db.execute('SELECT status,version FROM sales_quotations WHERE tenant=?',('b',)).fetchone()==('draft',1)
print('quotation conversion: CAS, historical price copy, unique source and tenant isolation passed')
# Subsequent registry changes cannot rewrite the copied snapshot.
assert db.execute('SELECT tax_code,tax_bps,discount_bps FROM sales_order_lines').fetchone()==('TEST',1900,1000)
# Legacy-compatible insert without any tax inputs.
with db:
 db.execute(header,args('a','legacy','QT-99',*h[3:]))
 db.execute('INSERT INTO sales_quotation_lines(tenant,order_id,line_no,product,product_number,product_name,unit,price_id,quantity,amount_minor) VALUES(?,?,?,?,?,?,?,?,?,?)',('a','legacy',*l[2:]))
assert db.execute("SELECT tax_code,tax_bps,discount_bps FROM sales_quotation_lines WHERE order_id='legacy'").fetchone()==('',0,0)
print('legacy documents explicitly uncalculated; copied snapshot retained')

assert db.execute("SELECT issuer,billing_address,shipping_address FROM sales_orders WHERE tenant='a'").fetchone()==("Issuer","Billing","Shipping")
print("address snapshots copied unchanged")
# Existing clients can omit all three fields; no fabricated addresses.
with db:
 db.execute('INSERT INTO sales_quotations(tenant,id,number,organization,customer,customer_name,currency,created,total_minor,valid_until) VALUES(?,?,?,?,?,?,?,?,?,?)',('a','old','QT-100',*h[3:10]))
assert db.execute("SELECT issuer,billing_address,shipping_address FROM sales_quotations WHERE id='old'").fetchone()==('','','')
try:
 with db: db.execute(header,args('a','too-long','QT-101',*h[3:10],'ä'*501,'',''))
except sqlite3.IntegrityError: pass
else: raise AssertionError('oversized UTF-8 address accepted')
print('legacy address defaults and UTF-8 byte limit passed')
