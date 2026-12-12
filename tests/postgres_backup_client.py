"""Exercise the actual restore script's version guard with isolated fake tools."""
import os
import pathlib
import subprocess
import tempfile

root = pathlib.Path(__file__).resolve().parents[1]
workflow = (root / '.github/workflows/kernel.yml').read_text()
assert 'image: postgres:17' in workflow
assert 'postgresql-client-17' in workflow
assert '/usr/lib/postgresql/17/bin >> "$GITHUB_PATH"' in workflow
with tempfile.TemporaryDirectory() as tmp:
    path = pathlib.Path(tmp)
    def tool(name, body):
        p = path / name
        p.write_text('#!/bin/bash\n' + body + '\n')
        p.chmod(0o755)
    tool('psql', 'echo 170012')
    tool('pg_dump', 'if [[ "$1" == --version ]]; then echo "pg_dump (PostgreSQL) $DUMP_VERSION"; else echo DUMP_REACHED; exit 42; fi')
    tool('pg_restore', 'echo "pg_restore (PostgreSQL) $RESTORE_VERSION"')
    tool('createdb', 'echo UNEXPECTED_CREATE; exit 99')
    for dump, restore, expected in [('16.16','17.12',1),('17.12','16.16',1),('17.12','17.9',42)]:
        env = dict(os.environ, PATH=tmp + ':' + os.environ['PATH'], PGDATABASE='fake', NEKO_DISPOSABLE_TEST_DB='1', DUMP_VERSION=dump, RESTORE_VERSION=restore)
        result = subprocess.run(['bash', str(root / 'scripts/postgres-restore-drill.sh')], env=env, capture_output=True, text=True)
        assert result.returncode == expected, result
        assert 'UNEXPECTED_CREATE' not in result.stdout
        if expected == 1:
            assert 'backup tool mismatch' in result.stderr
            assert 'DUMP_REACHED' not in result.stdout
        else:
            assert 'DUMP_REACHED' in result.stdout
print('PostgreSQL backup client: version mismatch rejected before dump; matching major accepted')
