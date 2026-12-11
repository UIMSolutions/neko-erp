import sqlite3,re,pathlib
root=pathlib.Path(__file__).resolve().parents[1]
s=(root/'source/neko/crm/adapters/sqlite.d').read_text()
db=sqlite3.connect(':memory:')
db.execute('CREATE TABLE crm_customers(tenant TEXT,id TEXT,name TEXT,organization TEXT,PRIMARY KEY(tenant,id))')
db.executemany('INSERT INTO crm_customers VALUES(?,?,?,?)',[('a','1','Old','sales'),('b','1','Other','sales')])
for ddl in re.findall(r'ensureColumn\("\w+", "([^\"]+)"\)',s): db.execute(ddl)
assert db.execute('SELECT partner_kind,partner_role,version FROM crm_customers WHERE tenant=?',('a',)).fetchone()==('organization','customer',1)
q=re.search(r'"(UPDATE crm_customers SET .*?RETURNING .*?)"',s)[1]
args=('New','person','both','active','a','1','sales','1')
assert db.execute(q,args).fetchone()[-2]==2
assert db.execute(q,args).fetchone() is None
assert db.execute(q,('Wrong','person','both','active','a','1','other','2')).fetchone() is None
assert db.execute('SELECT name,version FROM crm_customers WHERE tenant=?',('b',)).fetchone()==('Other',1)
try: db.execute(q,('Bad','invalid','both','active','a','1','sales','2'))
except sqlite3.IntegrityError: pass
else: raise AssertionError('missing kind constraint')
print('partner legacy migration, CAS, tenant/scope isolation and constraints passed')

assert db.execute(q,('New','person','both','inactive','a','1','sales','2')).fetchone()[-2:]==(3,'inactive')
assert db.execute(q,('New','person','both','archived','a','1','sales','2')).fetchone() is None
assert db.execute(q,('New','person','both','archived','a','1','sales','3')).fetchone()[-2:]==(4,'archived')
assert db.execute("SELECT status FROM crm_customers WHERE tenant='b'").fetchone()==('active',)
try: db.execute(q,('New','person','both','invalid','a','1','sales','4'))
except sqlite3.IntegrityError: pass
else: raise AssertionError('missing status constraint')
print('lifecycle SQL: legacy defaults, CAS and status constraint passed')
