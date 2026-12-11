"""Portable constraints and actual adapter inserts; not PG locks/RLS."""
import pathlib, sqlite3, re
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.create_function('octet_length',1,lambda s:len(s.encode()));db.create_function('btrim',1,lambda s:s.strip())
for pattern in ['001*','031*','033*']:
 for sql in next((root/'migrations/postgresql').glob(pattern)).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE crm_customers','CREATE TABLE purchase_requisitions (','CREATE TABLE purchase_rfq')):db.execute(sql)
s=(root/'source/neko/purchase/rfq/postgres.d').read_text()
h=re.search(r'"(INSERT INTO purchase_rfqs.*?)"',s)[1]; l=re.search(r'"(INSERT INTO purchase_rfq_suppliers.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
def reject(sql,*a):
 try:
  with db:db.execute(sql,args(*a))
 except sqlite3.IntegrityError:return
 raise AssertionError(a)
with db:
 for t in ['a','b']:
  db.execute('INSERT INTO purchase_requisitions(tenant,id,number,organization,requester,purpose,created) VALUES(?,?,?,?,?,?,?)',(t,'r','PR-1','org','u','need',1))
 db.execute("INSERT INTO crm_customers VALUES('a','s','Supplier','org')")
 db.execute(h,args('a','q','RFQ-1','r','org',1,100));db.execute(h,args('b','q','RFQ-1','r','org',1,100));db.execute(l,args('a','q','s','Snapshot'))
reject(l,'a','q','s','Duplicate');reject(l,'b','q','s','Cross tenant');reject(h,'a','q2','RFQ-1','r','org',1,100);reject(h,'a','q2','RFQ-2','missing','org',1,100);reject(h,'a','q2','RFQ-2','r','org',1,1)
try:
 with db:
  db.execute(h,args('a','q3','RFQ-3','r','org',1,100));db.execute(l,args('a','q3','missing','X'))
except sqlite3.IntegrityError:pass
assert db.execute("SELECT count(*) FROM purchase_rfqs WHERE id='q3'").fetchone()==(0,)
assert db.execute("SELECT supplier_name FROM purchase_rfq_suppliers WHERE tenant='a'").fetchone()==('Snapshot',)
print('rfqs: tenant keys, supplier FK, deadline, duplicates and rollback passed')
