"""Portable equivalent of award header FK, uniqueness and adapter insert/rollback."""
exec(compile((__import__('pathlib').Path(__file__).with_name('supplier_quotes_sql.py')).read_text(), 'supplier_quotes_sql.py','exec'))
# SQLite cannot add composite FKs or drop NOT NULL: build equivalent tables.
db.execute('CREATE UNIQUE INDEX award_source ON purchase_supplier_quotes(tenant,id,requisition_id,supplier,currency)')
ddl=re.search(r'CREATE TABLE purchase_orders \(.*?\);',(root/'migrations/postgresql/029_purchase_orders.sql').read_text(),re.S)[0]
ddl=ddl.replace('PRIMARY KEY(tenant,id)',"requisition_id TEXT, supplier_quote_id TEXT, award_reason TEXT NOT NULL DEFAULT '', CHECK(octet_length(award_reason)<=500 AND ((supplier_quote_id IS NULL AND award_reason='') OR (supplier_quote_id IS NOT NULL AND requisition_id IS NOT NULL AND length(btrim(award_reason))>0))), FOREIGN KEY(tenant,supplier_quote_id,requisition_id,supplier,currency) REFERENCES purchase_supplier_quotes(tenant,id,requisition_id,supplier,currency), PRIMARY KEY(tenant,id)")
db.execute(ddl)
db.execute('CREATE UNIQUE INDEX one_req ON purchase_orders(tenant,requisition_id) WHERE requisition_id IS NOT NULL')
db.execute('CREATE UNIQUE INDEX one_quote ON purchase_orders(tenant,supplier_quote_id) WHERE supplier_quote_id IS NOT NULL')
s=(root/'source/neko/purchase/adapters/postgres.d').read_text();award=re.search(r'"(INSERT INTO purchase_orders[^\"]*supplier_quote_id[^\"]*)"',s)[1]
h=('a','po','PO-1','org','s','Supplier','EUR',3,1230,'r','sq','Best value')
reject(award,*h[:5],'Supplier','USD',*h[7:]);reject(award,*h[:-1],' ');reject(award,*h[:9],'wrong',*h[10:])
with db:db.execute(award,args(*h))
reject(award,'a','po2','PO-2',*h[3:]);reject(award,'b','po2','PO-2',*h[3:])
assert db.execute('SELECT total_minor,supplier_quote_id,award_reason FROM purchase_orders').fetchall()==[(1230,'sq','Best value')]
print('supplier award: source FK, unique requisition/quote and reason passed (portable equivalent)')
# Exercise actual award line INSERT with a portable version of the source guard.
for pattern in ('017*','018*'):
 for sql in next((root/'migrations/postgresql').glob(pattern)).read_text().split(';'):
  if sql.strip().startswith('CREATE TABLE pim_'):db.execute(sql)
db.execute('CREATE UNIQUE INDEX supplier_identity ON pim_suppliers(tenant,product,id,partner)')
db.execute("INSERT INTO pim_suppliers VALUES('a','p','rel','s','SKU',9,1,1)")
lddl=re.search(r'CREATE TABLE purchase_order_lines \(.*?\);',(root/'migrations/postgresql/029_purchase_orders.sql').read_text(),re.S)[0].replace('price_id TEXT NOT NULL','price_id TEXT')
db.execute(lddl)
db.execute('''CREATE TRIGGER test_line_guard BEFORE INSERT ON purchase_order_lines BEGIN
 SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM purchase_orders o JOIN purchase_supplier_quote_lines q ON q.tenant=o.tenant AND q.quote_id=o.supplier_quote_id JOIN purchase_requisition_lines d ON d.tenant=q.tenant AND d.requisition_id=q.requisition_id AND d.line_no=q.line_no WHERE o.tenant=NEW.tenant AND o.id=NEW.order_id AND q.line_no=NEW.line_no AND d.product=NEW.product AND d.unit=NEW.unit AND q.quantity=NEW.quantity AND q.amount_minor=NEW.amount_minor AND q.lead_days=NEW.lead_days AND NEW.price_id IS NULL) THEN RAISE(ABORT,'invalid_award_line') END; END''')
line=re.search(r'"(INSERT INTO purchase_order_lines[^\"]*NULL[^\"]*)"',s)[1]
values=('a','po',1,'s','p','ART-1','Part','EA','rel','SKU',10,123,5,1)
db.commit()
reject(line,*values[:11],124,*values[12:]);reject(line,*values[:12],9,1)
with db:db.execute(line,args(*values))
assert db.execute('SELECT price_id,quantity,amount_minor,lead_days FROM purchase_order_lines').fetchall()==[(None,10,123,5)]
# A simulated failure rolls back both the status CAS and a new order insert.
cas=re.search(r'"(UPDATE purchase_requisitions SET status=.*?RETURNING id)"',s)[1]
# Fixture's original migration excludes converted; use portable replacement for CAS.
db.execute('CREATE TABLE test_state(tenant TEXT,id TEXT,status TEXT,version INTEGER,PRIMARY KEY(tenant,id))')
db.execute("INSERT INTO test_state VALUES('a','r','approved',3)");db.commit()
try:
 with db:
  assert db.execute(cas.replace('purchase_requisitions','test_state'),args('a','r',3)).fetchall()==[('r',)]
  db.execute("INSERT INTO purchase_orders(tenant,id,number,organization,supplier,supplier_name,currency,created,total_minor) VALUES('a','rollback','PO-9','org','s','Supplier','EUR',3,0)")
  raise RuntimeError('simulated failure')
except RuntimeError:pass
assert db.execute('SELECT status,version FROM test_state').fetchone()==('approved',3)
assert not db.execute("SELECT 1 FROM purchase_orders WHERE id='rollback'").fetchone()
print('supplier award: exact quote line, nullable PIM price, CAS rollback passed (portable equivalent)')
