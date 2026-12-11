"""Exercise actual portable DML and constraints; not PostgreSQL RLS or D validation."""
import pathlib, re, sqlite3
root=pathlib.Path(__file__).resolve().parents[1]
db=sqlite3.connect(':memory:');db.execute('PRAGMA foreign_keys=ON')
db.execute('CREATE TABLE crm_customers(tenant TEXT,id TEXT,organization TEXT,PRIMARY KEY(tenant,id))')
for stmt in (root/'migrations/postgresql/012_custom_fields.sql').read_text().split(';'):
    if stmt.strip().startswith('CREATE TABLE'): db.execute(stmt)
for t in ('a','b'): db.execute('INSERT INTO crm_customers VALUES(?,?,?)',(t,'p','sales'))
s=(root/'source/neko/customfields/adapters/postgres.d').read_text()
q=lambda prefix: re.search(r'"('+prefix+r'[^"\n]+)"',s)[1]
def bound(sql,args): return db.execute(sql,{str(i+1):v for i,v in enumerate(args)})
def execute_update(args): return bound(update,args)
define=q('INSERT INTO neko_field_definitions'); insert=q('INSERT INTO crm_custom_values'); update=q('UPDATE crm_custom_values')
assert bound(define,('a','flag','boolean','Aktiv','Active')).fetchone()==('flag',)
assert bound(define,('a','flag','text','Text','Text')).fetchone() is None
assert bound(insert,('a','p','flag','boolean','true','wrong')).fetchone() is None
assert bound(insert,('a','p','flag','boolean','true','sales')).fetchone()==(1,)
assert bound(insert,('a','p','flag','boolean','false','sales')).fetchone() is None
assert execute_update(('a','p','flag','boolean','false','sales',1)).fetchone()==(2,)
assert execute_update(('a','p','flag','boolean','true','sales',1)).fetchone() is None
assert execute_update(('a','p','flag','boolean','true','wrong',2)).fetchone() is None
for args in [('b','p','flag','boolean','true','sales'),('a','p','flag','text','true','sales')]:
    try: bound(insert,args) if args[0]=='b' else db.execute('UPDATE crm_custom_values SET kind=? WHERE tenant=?',('text','a'))
    except sqlite3.IntegrityError: pass
    else: raise AssertionError('foreign key accepted')
try: execute_update(('a','p','flag','boolean','maybe','sales',2))
except sqlite3.IntegrityError: pass
else: raise AssertionError('invalid boolean accepted')
print('custom fields: immutable definitions, tenant/type FK, scope, boolean constraint and CAS passed')
