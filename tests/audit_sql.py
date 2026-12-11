"""Execute the actual static schema SQL from the D adapter with Python SQLite."""
from pathlib import Path
import re, sqlite3
src=(Path(__file__).resolve().parents[1]/'source/neko/audit/adapters/sqlite.d').read_text()
db=sqlite3.connect(':memory:')
for sql in re.findall(r'run\("((?:CREATE TABLE|CREATE INDEX|CREATE TRIGGER)[^"]+)"\);',src):db.execute(sql)
insert=re.search(r'run\("(INSERT INTO audit_events[^"]+)"',src)[1]
query=re.search(r'run\("(SELECT tenant,actor[^"]+)"',src)[1]
for t in ('a','b','a','a'):db.execute(insert,(t,'admin','GET /api/v1/customers','result','200','request',1))
assert [r[-1] for r in db.execute(query,('a','0','0','2'))]==[4,3]
assert [r[-1] for r in db.execute(query,('a','3','3','2'))]==[1]
assert [r[-1] for r in db.execute(query,('b','0','0','2'))]==[2]
for sql in ('UPDATE audit_events SET actor=\'x\'','DELETE FROM audit_events'):
    try:db.execute(sql)
    except sqlite3.IntegrityError:pass
    else:raise AssertionError(sql)
print('audit schema, append-only triggers, tenant filter and cursor: passed')
