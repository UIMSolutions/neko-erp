"""Only run on an isolated local database, including under the restricted runtime role."""
import os
import pathlib

assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
records = "sustainability/records"
call(records, expected=401)
admin = login('system')
if not os.environ.get('NEKO_PG_DSN'):
    assert call(records, token=admin, expected=409)['error'] == 'postgres_required'
    raise SystemExit

a, b = ['use-' + uuid.uuid4().hex[:8] for _ in range(2)]
for tenant in (a, b):
    call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), admin)
x, y = login(a), login(b)
for k in (x, y):
    for org in ('depot', 'office'):
        call('organizations', dict(id=org, name=org, parent='', active=True), k)
body = dict(organization='depot', period='2026-12', metric='energy', meter='A', amount='0.1')
assert call(records, body, x, 201)['unit'] == 'kWh'
call(records, dict(body, meter=' A '), x, 409)
assert not call(records, token=y)['items']
call(records, dict(body, amount='900'), y, 201)
for invalid in [dict(meter=' '),dict(period='2028-13'),dict(period='2028-1'),dict(metric='gas'),
                dict(amount='1.0001'),dict(amount='-1'),dict(unit='L'),dict(meter='a\0b')]:
    call(records, dict(body, **invalid), x, 422)
call(records, {}, x, 400)
call(records, dict(body, organization='missing'), x, 403)
call(records, dict(body, meter='B', amount='0.2'), x, 201)
call(records, dict(body, metric='water', amount='0'), x, 201)
call(records, dict(body, metric='fuel', amount='123.456'), x, 201)
call(records, dict(body, period='2027-01', amount='5'), x, 201)
call(records, dict(body, organization='office', amount='200'), x, 201)
rows = call(records, token=x)['items']
assert len(rows) == 6 and rows[0]['period'] == '2027-01'
assert [r['monthlyTotal'] for r in rows] == ['5.000','0.300','0.300','123.456','0.000','200.000']
assert [r['unit'] for r in rows] == ['kWh','kWh','kWh','L','m³','kWh']
for user, org, rights in [('reader','depot',['sustainability.records.read']),
                          ('outside','office',['sustainability.records.read','sustainability.records.create'])]:
    call('roles', dict(id=user, permissions=rights, scope='own'), x)
    call('users', dict(id=user, password=pw, roles=[user], organization=org, active=True), x)
    k = login(a,user)
    result = call(records, token=k)
    assert result['items'] == [r for r in rows if r['organization'] == org]
    assert (result['organizations'] or []) == ([] if user == 'reader' else ['office'])
    call(records, dict(body, meter='C'), k, 403)
call('modules', {'id':'sustainability','enabled':False}, x)
call(records, token=x, expected=403)
call(records, body, x, 403)
print('Consumption totals, units, validation and isolation passed')
