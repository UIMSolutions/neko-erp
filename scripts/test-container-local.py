#!/usr/bin/env python3
"""Isolated native integration on a new disposable PostgreSQL 17 container."""
import os
import pathlib
import re
import secrets
import subprocess
import sys
import time
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]

def main():
    engine = os.environ.get('NEKO_CONTAINER_ENGINE', 'podman')
    if engine not in ('podman', 'docker'):
        raise ValueError('NEKO_CONTAINER_ENGINE must be podman or docker')
    name = 'neko-test-' + secrets.token_hex(8)
    pg, app, network, volume, image = (name+'-'+x for x in ('pg','app','net','data','image'))
    password, admin = secrets.token_hex(24), secrets.token_hex(24)
    dsn = f'host={pg} port=5432 dbname=neko user=neko password={password} connect_timeout=5'
    cleanup = []
    def run(*args, capture=False, env=None, timeout=120):
        return subprocess.run([engine,*args], cwd=ROOT, env=env, check=True,
                              stdout=subprocess.PIPE if capture else None,
                              text=True, timeout=timeout).stdout
    def create(args, remove, **kwargs):
        run(*args, **kwargs)
        cleanup.append(remove)
    def wait(check, label, seconds=120):
        until = time.monotonic()+seconds
        while time.monotonic()<until:
            try:
                if check():
                    print(label+' passed', flush=True); return
            except (OSError, subprocess.SubprocessError):
                pass
            time.sleep(2)
        raise RuntimeError(label+' timed out')
    print('Disposable test resources: '+name, flush=True)
    try:
        create(('network','create',network), ('network','rm',network))
        create(('volume','create',volume), ('volume','rm',volume))
        create(('build','-t',image,'.'), ('image','rm',image), timeout=1800)
        pg_env = dict(os.environ, POSTGRES_PASSWORD=password)
        create(('run','-d','--name',pg,'--network',network,'-v',volume+':/var/lib/postgresql/data',
                '-e','POSTGRES_USER=neko','-e','POSTGRES_DB=neko','-e','POSTGRES_PASSWORD','docker.io/library/postgres:17'),
               ('rm','-f',pg), env=pg_env, timeout=600)
        # TCP probe avoids the temporary socket-only initialization server.
        wait(lambda: run('exec',pg,'pg_isready','-h','127.0.0.1','-U','neko','-d','neko',capture=True,timeout=10), 'PostgreSQL readiness')
        app_env = dict(os.environ, NEKO_ADMIN_PASSWORD=admin, NEKO_PG_DSN=dsn)
        create(('run','-d','--name',app,'--network',network,'-p','127.0.0.1::8080',
                '--security-opt','no-new-privileges','--cap-drop','ALL','-e','NEKO_ADMIN_PASSWORD','-e','NEKO_PG_DSN',
                '-e','NEKO_OUTBOX_WORKER=0',image), ('rm','-f',app), env=app_env)
        binding=run('port',app,'8080/tcp',capture=True).strip()
        match=re.fullmatch(r'127\.0\.0\.1:(\d+)',binding)
        if not match or not 1<=int(match[1])<=65535:
            raise RuntimeError('Unexpected HTTP port binding')
        base='http://'+binding
        def ready():
            with urllib.request.urlopen(base+'/ready',timeout=3) as response:
                return response.status==200
        wait(ready,'ERP readiness')
        env=dict(os.environ, NEKO_DISPOSABLE_TEST_DB='1', NEKO_TEST_BASE_URL=base,
                 NEKO_ADMIN_PASSWORD=admin, NEKO_PG_DSN=dsn, PYTHONDONTWRITEBYTECODE='1')
        for test in ('security_http.py','inventory_http.py','inventory_receipt_http.py','inventory_shipment_http.py'):
            subprocess.run([sys.executable,'tests/'+test],cwd=ROOT,env=env,check=True,timeout=300)
        sql=(ROOT/'scripts/inventory-consistency.sql').read_text()
        result=subprocess.run([engine,'exec','-i',pg,'psql','-X','-At','-U','neko','-d','neko','-v','ON_ERROR_STOP=1','-c','SET row_security=off','-f','-'],
                              input=sql,text=True,stdout=subprocess.PIPE,check=True,timeout=60).stdout.strip().splitlines()
        if not result or result[-1]!='0':
            raise RuntimeError('Inventory consistency failed')
        print('Isolated container inventory integration passed',flush=True)
    finally:
        failed=False
        for command in reversed(cleanup):
            try: run(*command,timeout=60)
            except (OSError,subprocess.SubprocessError):
                failed=True; print('Cleanup failed: '+name+' '+command[0],file=sys.stderr)
        if failed: raise RuntimeError('Some disposable test resources remain: '+name)

if __name__=='__main__':
    main()
