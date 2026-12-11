"""Restore drill with real SQLite WAL data and actual audit schema."""
import pathlib, sqlite3, tempfile, subprocess, sys, re, stat
root = pathlib.Path(__file__).resolve().parents[1]
script = root / 'scripts/sqlite-backup.py'
with tempfile.TemporaryDirectory() as work:
    source, snapshot, restored = [pathlib.Path(work)/x for x in ('live.db','backup.db','restore.db')]
    db = sqlite3.connect(source)
    db.execute('PRAGMA journal_mode=WAL')
    text = (root/'source/neko/audit/adapters/sqlite.d').read_text()
    for sql in re.findall(r'run\("((?:CREATE TABLE|CREATE INDEX|CREATE TRIGGER)[^"]+)"\);',text): db.execute(sql)
    db.execute("INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES ('a','admin','test','result','200','id',1)")
    db.commit()
    db.execute("INSERT INTO audit_events(tenant,actor,action,phase,outcome,correlation,ts) VALUES ('b','admin','test','result','200','id2',2)")
    subprocess.run([sys.executable,script,source,snapshot],check=True)
    db.rollback(); db.close()
    assert stat.S_IMODE(snapshot.stat().st_mode)==0o600
    subprocess.run([sys.executable,script,snapshot,restored],check=True)
    with sqlite3.connect(restored) as r:
        assert r.execute('SELECT tenant FROM audit_events').fetchall()==[('a',)]
        try: r.execute('DELETE FROM audit_events')
        except sqlite3.IntegrityError: pass
        else: raise AssertionError('missing trigger')
    for src,dst in [(source,snapshot),(source,source),(pathlib.Path(work)/'missing',pathlib.Path(work)/'bad')]:
        assert subprocess.run([sys.executable,script,src,dst],capture_output=True).returncode != 0
    assert not (pathlib.Path(work)/'bad').exists()
print('SQLite WAL snapshot, restore, append-only protection and no-overwrite passed')
