"""Portable schema/adapter regression; not PostgreSQL triggers, locks or RLS."""
import pathlib,re,sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.create_function('octet_length',1,lambda s:len(s.encode('utf-8')))
db.create_function('btrim',1,lambda s:s.strip(' '))
for file in ['014_products.sql','031_purchase_requisitions.sql']:
 for sql in (root/'migrations/postgresql'/file).read_text().split(';'):
  if sql.strip().startswith(('CREATE TABLE pim_products','CREATE TABLE purchase_requisition','CREATE INDEX requisition_')):db.execute(sql)
s=(root/'source/neko/purchase/requisitions/postgres.d').read_text()
h=re.search(r'"(INSERT INTO purchase_requisitions.*?)"',s)[1];l=re.search(r'"(INSERT INTO purchase_requisition_lines.*?)"',s)[1];u=re.search(r'"(UPDATE purchase_requisitions.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
def reject(sql,*values):
 try:
  with db:db.execute(sql,args(*values))
 except sqlite3.IntegrityError:return
 raise AssertionError(values)
with db:
 db.execute("INSERT INTO pim_products(tenant,id,number,name,organization,kind,unit) VALUES('a','p','ART-1','Bolt','org','goods','EA')")
 db.execute(h,args('a','r','PR-1','org','requester','Need',1));db.execute(h,args('b','r','PR-1','org','requester','Need',1));db.execute(l,args('a','r',1,'p','ART-1','Bolt','EA',100,200))
reject(l,'b','r',1,'p','ART-1','Bolt','EA',100,200)
reject(l,'a','r',2,'p','ART-1','Bolt','EA',100,200)
reject(h,'a','r2','PR-1','org','requester','Need',1)
reject(h,'a','r2','PR-2','org','requester','ä'*251,1)
assert db.execute(u,args('a','r','submitted','',1,'draft')).fetchone()==('r',)
assert db.execute(u,args('a','r','approved','',1,'submitted')).fetchone() is None
db.commit()
reject(u,'a','r','rejected','',2,'submitted')
assert db.execute(u,args('a','r','approved','',2,'submitted')).fetchone()==('r',)
assert db.execute("SELECT status,version FROM purchase_requisitions WHERE tenant='b'").fetchone()==('draft',1)
assert db.execute("SELECT status,version FROM purchase_requisitions WHERE tenant='a'").fetchone()==('approved',3)
print('requisitions: tenant keys, snapshots, duplicate lines, byte limits and CAS passed')
