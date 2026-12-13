from test_target import test_base_url
"""Native offline recovery test: run only on a disposable migrated PostgreSQL DB."""
import json
import os
import secrets
import socket
import subprocess
import time
import urllib.error
import urllib.request

assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
assert os.environ.get('NEKO_PG_DSN')
original = os.environ['NEKO_ADMIN_PASSWORD']
replacement = secrets.token_urlsafe(32)
base = test_base_url()
if base != 'http://127.0.0.1:8080':
    raise SystemExit('Native recovery requires the fixed local application port 8080')
with socket.socket() as probe:
    probe.bind(('127.0.0.1', 8080))
env = dict(os.environ, NEKO_BIND='127.0.0.1')


def reset(password, expected=True):
    result = subprocess.run(['./neko-erp', 'reset-system-admin'],
                            input=password+'\n', text=True, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)
    assert (result.returncode == 0) == expected, 'Unexpected recovery exit status'


def verify(accepted, rejected=None):
    with subprocess.Popen(['./neko-erp'], env=env, stdout=subprocess.DEVNULL,
                          stderr=subprocess.DEVNULL) as server:
        try:
            for _ in range(60):
                assert server.poll() is None, 'ERP exited before readiness'
                try:
                    with urllib.request.urlopen(base+'/ready', timeout=2) as response:
                        if response.status == 200:
                            break
                except OSError:
                    time.sleep(1)
            else:
                raise AssertionError('ERP readiness timeout')
            for password, expected in [(accepted, 200)] + ([(rejected, 401)] if rejected else []):
                req = urllib.request.Request(base+'/api/v1/login', method='POST',
                    data=json.dumps(dict(tenant='system', user='admin', password=password)).encode(),
                    headers={'Content-Type':'application/json'})
                try:
                    with urllib.request.urlopen(req, timeout=10) as response:
                        assert response.status == expected and json.load(response).get('token')
                except urllib.error.HTTPError as error:
                    assert error.code == expected and json.load(error).get('error') == 'invalid_login'
        finally:
            server.terminate()
            try:
                server.wait(timeout=10)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait()


verify(original)
reset('short', expected=False)
verify(original)
try:
    reset(replacement)
    verify(replacement, original)
finally:
    reset(original)
verify(original, replacement)
print('Native PostgreSQL recovery: invalid input, changed password and restoration passed')
