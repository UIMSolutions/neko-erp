import urllib.request
from http_retry import open_request
from test_target import test_base_url

# Legacy entry points serve the same public sign-in shell, with identical browser protections.
def entry_shell(path):
    with open_request(urllib.request.Request(test_base_url() + path)) as response:
        assert response.status == 200 and response.headers.get_content_type() == 'text/html'
        assert response.headers['Cache-Control'] == 'no-store'
        assert response.headers['X-Frame-Options'] == 'DENY'
        assert response.headers['Content-Security-Policy']
        return response.read(), response.headers['Content-Security-Policy']

root_shell = entry_shell('/')
for slug in ('sustainability', 'educations', 'automotive', 'marketing', 'pim', 'inventories', 'scm', 'commerce', 'retail', 'operations', 'hcm', 'timesheet'):
    for suffix in ('', '/'):
        assert entry_shell('/apps/' + slug + suffix) == root_shell
print('ERP application links: all sign-in shells verified')
