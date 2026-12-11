"""Portable checks of actual migration DDL and adapter inserts; not PostgreSQL RLS."""
import pathlib,sqlite3,re
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON');db.create_function('octet_length',1,lambda s:len(s.encode()))
for sql in (root/'migrations/postgresql/037_inventory_master.sql').read_text().split(';'):
 if sql.strip().startswith(('CREATE TABLE','CREATE INDEX')):db.execute(sql)
s=(root/'source/neko/inventory/postgres.d').read_text()
h=re.search(r'"(INSERT INTO inventory_warehouses.*?)"',s)[1];l=re.search(r'"(INSERT INTO inventory_locations.*?)"',s)[1]
def args(*a):return {str(i+1):v for i,v in enumerate(a)}
def reject(sql,*a):
 try:
  with db:db.execute(sql,args(*a))
 except sqlite3.IntegrityError:return
 raise AssertionError(a)
with db:
 db.execute(h,args('a','w','WH-1','Main','org'));db.execute(h,args('a','w2','WH-2','Other','org'));db.execute(h,args('b','w','WH-1','Main','org'))
 db.execute(l,args('a','p','LOC-1','w','','Zone','zone'));db.execute(l,args('a','c','LOC-2','w','p','Bin','bin'))
reject(l,'a','x','LOC-3','w2','p','Wrong warehouse','bin');reject(l,'b','x','LOC-1','w','p','Wrong tenant','bin');reject(l,'a','x','LOC-3','w','x','Self','bin');reject(l,'a','x','LOC-3','w','','Wrong kind','other');reject(l,'a','x','LOC-2','w','','Duplicate','bin');reject(h,'a','x','WH-1','Duplicate','org');reject(h,'a','x','WH-3','ä'*101,'org')
assert db.execute("SELECT parent_id FROM inventory_locations WHERE id='c'").fetchone()==('p',)
assert db.execute("SELECT parent_id,status,version FROM inventory_locations WHERE id='p'").fetchone()==(None,'active',1)
print('inventory master: tenant and warehouse keys, hierarchy, kinds, byte limits and numbering uniqueness passed')
