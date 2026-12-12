"""Portable transaction model; native PostgreSQL and Argon2 require integration testing."""
import sqlite3
from pathlib import Path
src = Path('source/neko/iam/adapters/recoverypostgres.d').read_text()
assert 'db.transaction({' in src and 'jsonb_set' in src and 'RETURNING id' in src
assert 'local-maintenance' in src and 'iam.system_admin.recovered' in src
app = Path('source/app.d').read_text()
assert app.index('recoverSystemAdmin(new') < app.index('auto iam=new IdentityService')
assert 'stdin.readln()' in app
c = sqlite3.connect(':memory:')
c.executescript('''CREATE TABLE records(tenant TEXT,id TEXT,payload TEXT,PRIMARY KEY(tenant,id));
CREATE TABLE audit_events(action TEXT CHECK(action='recovered'));
INSERT INTO records VALUES('system','admin','{"hash":"old","active":true,"roles":["admin"],"organization":""}');
INSERT INTO records VALUES('other','admin','{"hash":"other"}');''')
def reset(audit):
    with c:
        changed=c.execute("UPDATE records SET payload=json_set(payload,'$.hash',?) WHERE tenant='system' AND id='admin' AND json_extract(payload,'$.active')=1 AND json_extract(payload,'$.roles[0]')='admin'", ('new',)).rowcount
        assert changed==1
        c.execute('INSERT INTO audit_events VALUES(?)',(audit,))
try:
    reset('invalid')
except sqlite3.IntegrityError:
    pass
else:
    raise AssertionError('audit failure must roll back')
assert c.execute("SELECT json_extract(payload,'$.hash') FROM records WHERE tenant='system'").fetchone()==('old',)
reset('recovered')
assert c.execute("SELECT json_extract(payload,'$.hash'),json_extract(payload,'$.roles[0]') FROM records WHERE tenant='system'").fetchone()==('new','admin')
assert c.execute("SELECT json_extract(payload,'$.hash') FROM records WHERE tenant='other'").fetchone()==('other',)
print('Admin recovery: portable transaction model and source guards passed')
