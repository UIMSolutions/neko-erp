"""Portable migration equivalent, actual adapter inserts; no PG locks/RLS."""
import pathlib,sqlite3,re
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.create_function('octet_length',1,lambda s:len(s.encode()));db.create_function('btrim',1,lambda s:s.strip())
for pat in ['001*','014*','031*','033*','034*']:
 for sql in next((root/'migrations/postgresql').glob(pat)).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE crm_customers','CREATE TABLE pim_products','CREATE TABLE purchase_requisition','CREATE TABLE purchase_rfq','CREATE TABLE purchase_supplier_quote')):db.execute(sql)
  elif sql.strip().startswith('ALTER TABLE') and ' ADD UNIQUE' in sql:
   m=re.search(r'ALTER TABLE (\w+) ADD UNIQUE\((.*?)\)',sql);db.execute(f'CREATE UNIQUE INDEX test_{m[1]} ON {m[1]}({m[2]})')
s=(root/'source/neko/purchase/supplierquotes/postgres.d').read_text();h=re.search(r'"(INSERT INTO purchase_supplier_quotes.*?)"',s)[1];l=re.search(r'"(INSERT INTO purchase_supplier_quote_lines.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
def reject(sql,*a):
 try:
  with db:db.execute(sql,args(*a))
 except sqlite3.IntegrityError:return
 raise AssertionError(a)
with db:
 db.execute("INSERT INTO crm_customers VALUES('a','s','Supplier','org')")
 db.execute("INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('a','p','ART-1','Part','org','goods','EA')")
 db.execute("INSERT INTO purchase_requisitions(tenant,id,number,organization,requester,purpose,created) VALUES('a','r','PR-1','org','u','need',1)")
 db.execute("INSERT INTO purchase_requisition_lines VALUES('a','r',1,'p','ART-1','Part','EA',10,100)")
 db.execute("INSERT INTO purchase_rfqs VALUES('a','q','RFQ-1','r','org',1,100)")
 db.execute("INSERT INTO purchase_rfq_suppliers VALUES('a','q','s','Historical')")
 db.execute(h,args('a','sq','SQ-1','q','r','s','Historical','EUR',2,100,1230));db.execute(l,args('a','sq','r',1,10,123,5))
reject(l,'a','sq','r',1,10,123,5);reject(l,'a','sq','r',2,10,123,5);reject(h,'a','sq2','SQ-2','q','r','missing','X','EUR',2,100,0);reject(h,'b','sq','SQ-1','q','r','s','X','EUR',2,100,0)
with db:db.execute(h,args('a','sq2','SQ-2','q','r','s','Historical','USD',2,100,1200))
reject(l,'a','sq2','r',1,11,120,5);reject(l,'a','sq2','r',1,10,-1,5);reject(l,'a','sq2','r',1,10,120,3651)
assert db.execute('SELECT quantity*amount_minor FROM purchase_supplier_quote_lines').fetchone()==(1230,)
print('supplier quotes: invited supplier, tenant FK, exact quantity and amount constraints passed')
