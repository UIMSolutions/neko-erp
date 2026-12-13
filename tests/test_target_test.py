"""No HTTP requests: check fail-closed target configuration."""
import os
from unittest.mock import patch
from test_target import test_base_url

for flag, url, expected in (
    ('1', 'http://127.0.0.1:37295', True),
    ('1', 'http://127.0.0.1:37295/', True),
    ('0', 'http://127.0.0.1:37295', False),
    ('1', '', False),
    ('1', 'http://127.0.0.1', False),
    ('1', 'http://127.0.0.1:0', False),
    ('1', 'http://127.0.0.1:99999', False),
    ('1', 'http://example.org:8080', False),
    ('1', 'http://user:pw@127.0.0.1:8080', False),
    ('1', 'http://127.0.0.1:8080/api/v1', False),
):
    with patch.dict(os.environ, {'NEKO_DISPOSABLE_TEST_DB': flag, 'NEKO_TEST_BASE_URL': url}):
        try:
            actual = test_base_url()
        except SystemExit:
            assert not expected, url
        else:
            assert expected and actual == url.rstrip('/'), url
print('Explicit disposable HTTP target checks passed')
