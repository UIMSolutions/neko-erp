from test_target import test_base_url
"""Check headers and health against a disposable running kernel."""
import urllib.request, json, os
for path in ('/', '/assets/app.js', '/health', '/ready'):
    with urllib.request.urlopen(test_base_url()+path, timeout=5) as r:
        assert r.status == 200
        assert r.headers['X-Content-Type-Options'] == 'nosniff'
        assert r.headers['X-Frame-Options'] == 'DENY'
        assert "frame-ancestors 'none'" in r.headers['Content-Security-Policy']
        assert r.headers['Cache-Control'] == 'no-store'
        if path == '/ready': assert json.load(r)['status'] == 'ready'
print('HTTP security headers and health passed')
