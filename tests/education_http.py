"""Only run on an isolated local database, including under the restricted runtime role."""
import os
import pathlib

assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
records = "education/records"
call(records, expected=401)
admin = login('system')
if not os.environ.get('NEKO_PG_DSN'):
    assert call(records, token=admin, expected=409)['error'] == 'postgres_required'
    raise SystemExit

a, b = ['edu-' + uuid.uuid4().hex[:8] for _ in range(2)]
for tenant in (a, b):
    call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), admin)
x, y = login(a), login(b)
for k in (x, y):
    for org in ('depot', 'office'):
        call('organizations', dict(id=org, name=org, parent='', active=True), k)
from datetime import date, timedelta
today = date.fromisoformat(call(records, token=x)['asOf'])
body = dict(organization='depot', person='001', qualification='First aid', certificate='A1',
            starts=str(today), ends=str(today+timedelta(days=30)))
first = call(records, body, x, 201)
assert first['status'] == 'expiring'
call(records, body, x, 409)
assert not call(records, token=y)['items']
call(records, body, y, 201)
for invalid in [dict(person=' '),dict(ends='2027-02-29'),dict(starts='2099-12-31'),
                dict(certificate='x'*81),dict(qualification='a\0b')]:
    call(records, dict(body, **invalid), x, 422)
call(records, {}, x, 400)
call(records, dict(body, organization='missing'), x, 403)
for user, org, rights in [('reader','depot',['education.records.read']),
                          ('outside','office',['education.records.read','education.records.create'])]:
    call('roles', dict(id=user, permissions=rights, scope='own'), x)
    call('users', dict(id=user, password=pw, roles=[user], organization=org, active=True), x)
    k = login(a,user)
    result = call(records, token=k)
    assert (result['items'] or []) == ([first] if user == 'reader' else [])
    assert (result['organizations'] or []) == ([] if user == 'reader' else ['office'])
    call(records, dict(body, certificate='B1'), k, 403)
call('modules', {'id':'education','enabled':False}, x)
call(records, token=x, expected=403)
call(records, body, x, 403)
print('Education HTTP checks passed')
