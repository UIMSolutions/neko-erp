"""Portable DDL and adapter insert regression; not PostgreSQL locks/RLS or D execution."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
for file in ['001_initial.sql','014_products.sql','017_product_suppliers.sql','018_product_prices.sql','029_purchase_orders.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE crm_customers','CREATE TABLE pim_','CREATE TABLE purchase_','CREATE INDEX purchase_','CREATE UNIQUE INDEX purchase_')):db.execute(sql)
s=(root/'source/neko/purchase/adapters/postgres.d').read_text()
header=re.search(r'"(INSERT INTO purchase_orders.*?)"',s)[1];line=re.search(r'"(INSERT INTO purchase_order_lines.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
def reject(sql,values):
 try:
  with db:db.execute(sql,args(*values))
 except sqlite3.IntegrityError:return
 raise AssertionError(values)
for t in ['a','b']:
 for c in ['s','s2']:db.execute('INSERT INTO crm_customers VALUES(?,?,?,?)',(t,c,'Supplier','org'))
 db.execute('INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES(?,?,?,?,?,?,?)',(t,'p','ART-1','Bolt','org','goods','EA'))
 db.execute('INSERT INTO pim_prices VALUES(?,?,?,?,?,?,?,?,?,?)',(t,'p','pr','purchase','EUR',199,1,0,0,1))
 for rid,partner in [('r','s'),('r2','s2')]:db.execute('INSERT INTO pim_suppliers VALUES(?,?,?,?,?,?,?,?)',(t,'p',rid,partner,'SKU',5,100,1))
db.commit()
h=('a','o','PO-1','org','s','Supplier','EUR',1,19900)
l=('a','o',1,'s','p','ART-1','Bolt','EA','pr','r','SKU',100,199,5,100)
with db:db.execute(header,args(*h));db.execute(line,args(*l))
assert db.execute('SELECT status,version,total_minor FROM purchase_orders').fetchone()==('draft',1,19900)
with db:db.execute('UPDATE pim_prices SET amount_minor=999');db.execute("UPDATE pim_suppliers SET sku='NEW',minimum=200,lead_days=9")
assert db.execute('SELECT supplier_sku,amount_minor,lead_days,minimum FROM purchase_order_lines').fetchone()==('SKU',199,5,100)
reject(header,('a','o2',*h[2:]))
with db:db.execute(header,args('b',*h[1:]))
for bad in [('a','o',2,*l[3:]),('a','o',2,'s2',*l[4:]),('a','missing',*l[2:]),('b','o',1,*l[3:9],'r2',*l[10:]),('b','o',1,*l[3:11],99,*l[12:]),('b','o',1,*l[3:13],3651,l[14]),('b','o',1,*l[3:8],'missing',*l[9:])]:reject(line,bad)
try:
 with db:
  db.execute(header,args('a','rollback','PO-2',*h[3:]));db.execute(line,args('a','rollback',1,*l[3:11],0,*l[12:]))
except sqlite3.IntegrityError:pass
assert not db.execute("SELECT 1 FROM purchase_orders WHERE id='rollback'").fetchone()
assert db.execute("SELECT count(*) FROM purchase_order_lines WHERE tenant='b'").fetchone()==(0,)
print('purchase orders: snapshots, minimum, supplier identity, tenant keys and rollback passed')
# SQLite cannot drop named CHECK constraints; rebuild a portable equivalent
# from the original DDL and exercise the actual adapter CAS statement.
ddl=re.search(r'CREATE TABLE purchase_orders \(.*?\);',(root/'migrations/postgresql/029_purchase_orders.sql').read_text(),re.S)[0]
ddl=ddl.replace('CREATE TABLE purchase_orders','CREATE TABLE lifecycle').replace("CHECK(status='draft')","CHECK(status IN ('draft','released','cancelled'))").replace('CHECK(version=1)',"CHECK(version>0), cancellation_reason TEXT NOT NULL DEFAULT '' CHECK(length(CAST(cancellation_reason AS BLOB))<=500 AND ((status='cancelled' AND length(trim(cancellation_reason))>0) OR (status<>'cancelled' AND cancellation_reason='')))")
db.execute(ddl)
db.execute('INSERT INTO lifecycle(tenant,id,number,organization,supplier,supplier_name,currency,created,total_minor) SELECT tenant,id,number,organization,supplier,supplier_name,currency,created,total_minor FROM purchase_orders')
db.commit()
cas=re.search(r'"(UPDATE purchase_orders SET status=.*?RETURNING id)"',s)[1].replace('UPDATE purchase_orders','UPDATE lifecycle')
assert not db.execute(cas,args('a','o','released','',2,'org')).fetchall()
assert not db.execute(cas,args('a','o','released','',1,'other')).fetchall()
reject(cas,('a','o','cancelled','',1,'org'))
with db:assert db.execute(cas,args('a','o','released','',1,'org')).fetchall()==[('o',)]
assert not db.execute(cas,args('a','o','cancelled','duplicate',2,'org')).fetchall()
with db:assert db.execute(cas,args('b','o','cancelled','duplicate',1,'org')).fetchall()==[('o',)]
assert db.execute('SELECT tenant,status,version,cancellation_reason FROM lifecycle ORDER BY tenant').fetchall()==[('a','released',2,''),('b','cancelled',2,'duplicate')]
print('purchase lifecycle: scoped CAS, terminal state and cancellation reason passed (portable equivalent)')
# Conversion: portable equivalent of migration 032; PG trigger/locks not exercised.
reqddl=re.search(r'CREATE TABLE purchase_requisitions \(.*?\);',(root/'migrations/postgresql/031_purchase_requisitions.sql').read_text(),re.S)[0]
reqddl=reqddl.replace("'rejected','cancelled'))","'rejected','cancelled','converted'))",1)
db.create_function('octet_length',1,lambda s:len(s.encode('utf-8')))
db.create_function('btrim',1,lambda s:s.strip(' '))
db.execute(reqddl)
# SQLite requires the composite FK at table creation.
convddl=re.search(r'CREATE TABLE purchase_orders \(.*?\);',(root/'migrations/postgresql/029_purchase_orders.sql').read_text(),re.S)[0]
convddl=convddl.replace('CREATE TABLE purchase_orders','CREATE TABLE converted_orders').replace('PRIMARY KEY(tenant,id)', 'requisition_id TEXT, FOREIGN KEY(tenant,requisition_id) REFERENCES purchase_requisitions(tenant,id), PRIMARY KEY(tenant,id)')
db.execute(convddl)
idx=re.search(r'CREATE UNIQUE INDEX purchase_order_once_per_requisition.*?;', (root/'migrations/postgresql/032_requisition_conversion.sql').read_text())[0].replace('ON purchase_orders','ON converted_orders')
db.execute(idx)
for t in ('a','b'):db.execute("INSERT INTO purchase_requisitions(tenant,id,number,organization,requester,purpose,created,status,version) VALUES(?, 'req','PR-1','org','user','Need',1,'approved',3)",(t,))
db.commit()
ins=re.search(r'"(INSERT INTO purchase_orders\([^"\n]*requisition_id[^"\n]*?)"',s)[1].replace('INSERT INTO purchase_orders','INSERT INTO converted_orders')
cas2=re.search(r'"(UPDATE purchase_requisitions SET status=.*?RETURNING id)"',s)[1]
with db:
 db.execute(ins,args('a','conv','PO-9',*h[3:],'req'))
 assert db.execute(cas2,args('a','req',3)).fetchall()==[('req',)]
assert not db.execute(cas2,args('a','req',3)).fetchall()
reject(ins,('a','conv2','PO-10',*h[3:],'req'))
reject(ins,('a','conv2','PO-10',*h[3:],'missing'))
assert db.execute("SELECT status FROM purchase_requisitions WHERE tenant='b'").fetchone()==('approved',)
try:
 with db:
  db.execute(ins,args('b','conv','PO-9',*h[3:],'req'))
  assert db.execute(cas2,args('b','req',3)).fetchall()==[('req',)]
  raise RuntimeError('simulated failure')
except RuntimeError:pass
assert db.execute("SELECT status FROM purchase_requisitions WHERE tenant='b'").fetchone()==('approved',)
assert not db.execute("SELECT 1 FROM converted_orders WHERE tenant='b'").fetchall()
print('requisition conversion: unique reference, tenant FK, CAS and rollback passed (portable equivalent)')
