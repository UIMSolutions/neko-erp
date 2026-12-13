import io
import os
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request
from http_retry import open_request

base = 'http://127.0.0.1:18080'
url = base + '/api/v1/login'
req = Request(url, data=b'{}')
def error(code=429, delay='60'):
    return HTTPError(url, code, 'test', {'Retry-After': delay}, io.BytesIO())

def check(request, errors, expected_calls, retry=True, disposable='1', success=False):
    with patch.dict(os.environ, {'NEKO_DISPOSABLE_TEST_DB': disposable, 'NEKO_TEST_BASE_URL': base}), \
         patch('urllib.request.urlopen', side_effect=errors) as opener, \
         patch('time.sleep') as sleep:
        try:
            assert open_request(request, retry_login=retry) == 'ok'
            assert success
        except HTTPError:
            assert not success
        assert opener.call_count == expected_calls
        assert sleep.call_count == expected_calls - 1
        if sleep.call_count:
            assert all(c.args == (61,) for c in sleep.call_args_list)

check(req, [error(), 'ok'], 2, success=True)
check(req, [error(), error(), error()], 3)
check(req, [error(401)], 1)
check(req, [error(delay='999')], 1)
check(req, [error()], 1, retry=False)
check(req, [error()], 1, disposable='0')
check(Request(url.replace('login','products'),data=b'{}'), [error()], 1)
check(Request(url), [error()], 1)
print('HTTP test login retry: bounded, disposable, login-only, Retry-After passed')

# Integration scripts share smoke.py's helper via exec; verify all independent clients.
import ast
from pathlib import Path
for name in ('contributions', 'notifications', 'preferences', 'smoke', 'audit'):
    tree = ast.parse(Path(__file__).with_name(name + '.py').read_text())
    calls = [n for n in ast.walk(tree) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == 'open_request']
    assert len(calls) == 1 and any(k.arg == 'retry_login' for k in calls[0].keywords), name
print('HTTP test client wiring passed')
