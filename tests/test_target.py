"""Explicit loopback target for disposable HTTP tests; no default server."""
import os
from urllib.parse import urlsplit

def test_base_url():
    if os.environ.get('NEKO_DISPOSABLE_TEST_DB') != '1':
        raise SystemExit('NEKO_DISPOSABLE_TEST_DB=1 required')
    endpoint = os.environ.get('NEKO_TEST_BASE_URL', '').rstrip('/')
    try:
        u = urlsplit(endpoint)
        valid = (u.scheme == 'http' and u.hostname in ('127.0.0.1', 'localhost', '::1')
                 and u.port is not None and 1 <= u.port <= 65535 and u.username is None
                 and u.password is None and not u.path and not u.query and not u.fragment)
    except ValueError:
        valid = False
    if not valid:
        raise SystemExit('Explicit local NEKO_TEST_BASE_URL with port required')
    return endpoint
