"""Run only on the disposable ERP integration database."""
import os
import pathlib
from concurrent.futures import ThreadPoolExecutor

assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
events, registrations = 'marketing-events', 'marketing-registrations'
call(events, expected=401)
admin = login('system')
if not os.environ.get('NEKO_PG_DSN'):
    assert call(events, token=admin, expected=409)['error'] == 'postgres_required'
    raise SystemExit

a, b = ['event-' + uuid.uuid4().hex[:8] for _ in range(2)]
for tenant in (a, b):
    call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), admin)
x, y = login(a), login(b)
for org in ('sales', 'other'):
    call('organizations', dict(id=org, name=org, parent='', active=True), x)
body = dict(organization='sales', title='Workshop', date='2028-02-29')
for change in [dict(title=' '), dict(date='2027-02-29'), dict(title='x'*161)]:
    call(events, {**body, **change}, x, 422)
call(events, {}, x, 400)
event = call(events, body, x, 201)
assert call(events, token=x)['items'] == [event]
assert not call(events, token=y)['items']
query = registrations + '?eventId=' + event['id']
call(query, token=y, expected=403)
def customer(org, role='customer'):
    return call('customers', dict(name='Client', organization=org, role=role), x, 201)['id']
client = customer('sales')
data = dict(eventId=event['id'], customer=client)
call(registrations, data, y, 403)
call(registrations, dict(data, customer=customer('other')), x, 403)
call(registrations, dict(data, customer=customer('sales','supplier')), x, 422)
inactive = customer('sales')
call('customers/update', dict(id=inactive, name='Client', kind='organization', role='customer',
                              status='inactive', version=1), x)
call(registrations, dict(data, customer=inactive), x, 422)
def attempt(_):
    req = urllib.request.Request(base + registrations, data=json.dumps(data).encode(),
        headers={'Content-Type':'application/json', 'Authorization':'Bearer ' + x})
    try:
        with urllib.request.urlopen(req, timeout=15) as result:
            return result.status
    except urllib.error.HTTPError as error:
        return error.code
with ThreadPoolExecutor(max_workers=2) as pool:
    assert sorted(pool.map(attempt, range(2))) == [201,409]
assert call(query, token=x)['customers'] == [client]
for user, org, rights in [('reader','sales',['crm.customers.read','crm.marketing.read']),
                          ('outside','other',['crm.customers.read','crm.marketing.read','crm.marketing.manage']),
                          ('planner','sales',['crm.marketing.read','crm.marketing.manage'])]:
    call('roles', dict(id=user, permissions=rights, scope='own'), x)
    call('users', dict(id=user, password=pw, roles=[user], organization=org, active=True), x)
    k = login(a,user)
    call(registrations, data, k, 403)
    if user == 'reader':
        assert call(query, token=k)['customers'] == [client]
        call(events, body, k, 403)
    else:
        call(query, token=k, expected=403)
        if user == 'outside':
            assert not call(events, token=k)['items']
            call(events, body, k, 403)
call('modules', {'id':'crm', 'enabled':False}, x)
call(events, token=x, expected=403)
call(query, token=x, expected=403)
print('CRM events, registration conflict, scope and tenant checks passed')
