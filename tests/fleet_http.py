"""Only run on an isolated local database, including under the restricted runtime role."""
import os
import pathlib
from concurrent.futures import ThreadPoolExecutor

assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
vehicles, assignments, cancel = 'fleet/vehicles', 'fleet/assignments', 'fleet/cancel'
call(vehicles, expected=401)
admin = login('system')
if not os.environ.get('NEKO_PG_DSN'):
    assert call(vehicles, token=admin, expected=409)['error'] == 'postgres_required'
    raise SystemExit

a, b = ['fleet-' + uuid.uuid4().hex[:8] for _ in range(2)]
for tenant in (a, b):
    call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), admin)
x, y = login(a), login(b)
for k in (x, y):
    for org in ('depot', 'office'):
        call('organizations', dict(id=org, name=org, parent='', active=True), k)
body = dict(number=' van-1 ', model='Van', organization='depot', plate='B AB 123')
v = call(vehicles, body, x, 201)
assert v['number'] == 'VAN-1'
call(vehicles, dict(body, number='VAN-1'), x, 409)
call(vehicles, dict(body, number=' '), x, 422)
call(vehicles, dict(body, organization='missing'), x, 403)
call(vehicles, {}, x, 400)
other = call(vehicles, body, y, 201)
assert call(vehicles, token=y)['items'] == [other]
data = dict(vehicle=v['id'], destination='office', starts='2028-02-28', ends='2028-02-29')
def check(k, start, end, status=200):
    return call(assignments + '?vehicle=' + v['id'] + '&starts=' + start + '&ends=' + end,
                token=k, expected=status)
check(y, data['starts'], data['ends'], 403)
call(assignments, data, y, 403)
call(assignments, dict(data, destination='unknown'), x, 403)
call(assignments, dict(data, starts='2028-03-01'), x, 422)
call(assignments, dict(data, ends='2028-02-30'), x, 422)
assert check(x, data['starts'], data['ends'])['available']

def attempt(_):
    req = urllib.request.Request(base + assignments, data=json.dumps(data).encode(),
        headers={'Content-Type':'application/json', 'Authorization':'Bearer ' + x})
    try:
        with urllib.request.urlopen(req, timeout=15) as result:
            return result.status
    except urllib.error.HTTPError as error:
        return error.code
with ThreadPoolExecutor(max_workers=2) as pool:
    statuses = sorted(pool.map(attempt, range(2)))
    assert statuses == [201,409], statuses
row, = check(x, data['starts'], data['ends'])['items']
assert not check(x, '2028-02-29', '2028-03-02')['available']
call(assignments, dict(data, starts='2028-02-29', ends='2028-03-02'), x, 409)
call(assignments, dict(data, starts='2028-02-01', ends='2028-03-02'), x, 409)
call(assignments, dict(data, starts='2028-03-01', ends='2028-03-01'), x, 201)
call(assignments, dict(data, vehicle=other['id']), y, 201)
remove = dict(vehicle=v['id'], id=row['id'], destination='office')
call(cancel, remove, y, 403)
for user, org, rights in [('reader','depot',['fleet.vehicles.read']),
                          ('outside','office',['fleet.vehicles.read','fleet.assignments.manage']),
                          ('planner','depot',['fleet.vehicles.read','fleet.assignments.manage'])]:
    call('roles', dict(id=user, permissions=rights, scope='own'), x)
    call('users', dict(id=user, password=pw, roles=[user], organization=org, active=True), x)
    k = login(a,user)
    call(vehicles, dict(body, number='NEW'), k, 403)
    call(assignments, data, k, 403)
    call(cancel, remove, k, 403)
    if user == 'outside':
        assert not call(vehicles, token=k)['items']
        check(k, data['starts'], data['ends'], 403)
    else:
        hidden = check(k, data['starts'], data['ends'])
        assert not hidden['available'] and not hidden['items'][0]['destination'] and not hidden['items'][0]['id']
        call(assignments, dict(data, destination='depot', starts='2028-04-01', ends='2028-04-02'),
             k, 201 if user == 'planner' else 403)
call(cancel, dict(remove, destination='depot'), x, 409)
call(cancel, remove, x)
call(cancel, remove, x, 409)
assert check(x, data['starts'], data['ends'])['available']
call(assignments, data, x, 201)
call('modules', {'id':'fleet','enabled':False}, x)
call(vehicles, token=x, expected=403)
call(assignments, data, x, 403)
print('Fleet permissions, isolation, inclusive dates, concurrent reservations and cancellation passed')
