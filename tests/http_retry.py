"""Bounded login-only retry for disposable integration tests."""
import os
import time
import urllib.error
import urllib.request


def open_request(req, *, retry_login=False):
    base = os.environ.get('NEKO_TEST_BASE_URL', '').rstrip('/')
    login_url = base + '/api/v1/login'

    for attempt in range(3):
        try:
            return urllib.request.urlopen(req, timeout=15)
        except urllib.error.HTTPError as error:
            if not (
                retry_login
                and base
                and os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
                and req.full_url == login_url
                and req.get_method() == 'POST'
                and error.code == 429
                and attempt < 2
            ):
                raise

            delay = error.headers.get('Retry-After', '')
            if not delay.isascii() or not delay.isdecimal() or not 1 <= int(delay) <= 60:
                raise

            error.close()
            print('Login throttled; respecting Retry-After', flush=True)
            time.sleep(int(delay) + 1)
