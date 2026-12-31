"""Only run on an isolated local database, including under the restricted runtime role."""
from datetime import date, timedelta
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
    call('fleet/service?vehicle=x', token=admin, expected=409)
    call('fleet/meter', {}, admin, 409)
    call('fleet/plates',{},admin,409)
    call('fleet/plates/stock',{},admin,409)
    call('fleet/drives',{},admin,409)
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

def attempt(_, route=assignments, payload=data):
    req = urllib.request.Request(base + route, data=json.dumps(payload).encode(),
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
service, finish = 'fleet/service', 'fleet/finish'
query = service + '?vehicle=' + v['id']
call(query, expected=401)
call(query, token=y, expected=403)
call(query, token=login(a,'outside'), expected=403)
read_key = login(a,'reader')
assert not call(query, token=read_key)['writable']
call('roles', dict(id='mechanic', permissions=['fleet.vehicles.read','fleet.service.manage'], scope='own'), x)
call('users', dict(id='mechanic',password=pw,roles=['mechanic'],organization='depot',active=True), x)
mechanic = login(a,'mechanic')
today = call(query,token=mechanic)['asOf']
entry = dict(vehicle=v['id'], kind='inspection', reference='Annual', starts=today, ends=today)
call(service,entry,read_key,403)
call(service,entry,y,403)
call(service,dict(entry,kind='unknown'),x,422)
call(service,dict(entry,reference=' '),x,422)
call(service,dict(entry,ends='9999-12-31'),x,422)
inspection = call(service,entry,mechanic,201)
assert inspection['status']=='due'
call(service,dict(entry,reference=' Annual '),x,409)
completion = dict(vehicle=v['id'],id=inspection['id'],outcome='failed')
call(finish,completion,read_key,403)
call(finish,completion,y,403)
call(finish,dict(completion,outcome='done'),mechanic,409)
second = call(vehicles,dict(body,number='VAN2'),x,201)
call(finish,dict(completion,vehicle=second['id']),x,409)
call(finish,completion,mechanic)
call(finish,dict(completion,outcome='passed'),x,409)
closed, = call(query,token=read_key)['items']
assert closed['status']=='failed' and closed['completed']==today
task = call(service,dict(entry,kind='maintenance',starts='2000-01-01',ends='2000-01-01'),mechanic,201)
assert task['status']=='overdue'
call(finish,dict(completion,id=task['id'],outcome='done'),mechanic)
warranty = dict(entry,kind='warranty',starts='2000-01-01')
call(service,dict(warranty,ends='1999-12-31'),x,422)
w = call(service,warranty,x,201)
assert w['status']=='expiring'
call(finish,dict(completion,id=w['id'],outcome='done'),x,409)
assert {item['status'] for item in call(query,token=x)['items']} == {'failed','done','expiring'}
assert not call(service+'?vehicle='+second['id'],token=x)['items']
meter = 'fleet/meter'
reading = dict(vehicle=v['id'],unit='km',value='100')
call(meter,reading,read_key,403)
call(meter,reading,y,403)
for bad in ('-1','1.5','1000000000',''):
    call(meter,dict(reading,value=bad),mechanic,422)
call(meter,dict(reading,unit='mi'),mechanic,422)
plan = dict(entry,reference='Oil',kind='maintenance',unit='km',interval='10',
            starts='2099-12-31',ends='2099-12-31')
call(service,plan,mechanic,409)
cover = dict(warranty,reference='Engine',unit='h',limit='20',ends='2099-12-31')
assert call(service,cover,mechanic,201)['status']=='unknown'
call(meter,reading,mechanic,201)
call(meter,reading,mechanic,409)
call(meter,dict(reading,value='99'),mechanic,409)
assert call(service,plan,mechanic,201)['limit']=='110'
call(service,dict(plan,interval='999999999'),mechanic,422)
call(meter,dict(reading,unit='h',value='19'),mechanic,201)
call(meter,dict(reading,value='110'),mechanic,201)
def statuses():
    return {i['reference']:i['status'] for i in call(query,token=read_key)['items']}
assert statuses()['Oil']=='due' and statuses()['Engine']=='active'
call(meter,dict(reading,unit='h',value='20'),mechanic,201)
call(meter,dict(reading,value='111'),mechanic,201)
assert statuses()['Oil']=='overdue' and statuses()['Engine']=='expired'
assert len(call(query,token=x)['meters'])==2
assert not call(service+'?vehicle='+second['id'],token=x)['meters']
call(service,dict(entry,checklist=['Wheel',' Wheel']),mechanic,422)
call(service,dict(plan,checklist=['Wheel']),mechanic,422)
checklist_entry = call(service,dict(entry,reference='Safety',checklist=['Lights','Brake']),mechanic,201)
report = dict(completion,id=checklist_entry['id'],results=['passed','failed'])
call(finish,dict(report,results=['failed']),mechanic,409)
call(finish,dict(report,outcome='passed'),mechanic,422)
call(finish,report,mechanic)
saved = next(i for i in call(query,token=read_key)['items'] if i['id']==checklist_entry['id'])
assert saved['results']==report['results'] and saved['status']=='failed'
call(meter,dict(reading,value='112'),mechanic,201)

# A repeated completion must close the original and create exactly one successor.
for bad in ('0','-1','1.5','3651'):
    call(service,dict(plan,repeatDays=bad),mechanic,422)
for invalid in (entry, warranty):
    call(service,dict(invalid,repeatDays='30'),mechanic,422)
cycle = call(service,dict(plan,reference='Filters',repeatDays='30'),mechanic,201)
call(meter,dict(reading,value='150'),mechanic,201)
done = dict(completion,id=cycle['id'],outcome='done')
call(finish,done,read_key,403)
call(finish,done,y,403)
with ThreadPoolExecutor(max_workers=2) as pool:
    codes = sorted(pool.map(lambda i: attempt(i,finish,done),range(2)))
    assert codes == [200,409], codes
def series(name):
    return [i for i in call(query,token=read_key)['items'] if i['reference']==name]
child, original = series('Filters')
assert original['outcome']=='done' and child['previousId']==cycle['id']
assert child['limit']=='160' and child['interval']=='10' and child['unit']=='km'
next_date = (date.fromisoformat(original['completed'])+timedelta(days=30)).isoformat()
assert child['starts']==child['ends']==next_date and child['repeatDays']=='30'
call(finish,dict(done,id=child['id'],stopSeries=True),mechanic)
assert len(series('Filters'))==2 and all(i['outcome']=='done' for i in series('Filters'))

# A duplicate future date must leave the original open. Ending the series is explicit.
calendar = dict(entry,kind='maintenance',reference='Belts')
first = call(service,dict(calendar,repeatDays='30'),mechanic,201)
call(service,dict(calendar,starts=next_date,ends=next_date),mechanic,201)
conflict = dict(done,id=first['id'])
assert call(finish,conflict,mechanic,409)['error']=='follow_up_conflict'
assert all(not i['outcome'] for i in series('Belts'))
call(finish,dict(conflict,stopSeries=True),mechanic)
plain = call(service,dict(calendar,reference='Timing',repeatDays='1'),mechanic,201)
call(finish,dict(done,id=plain['id']),mechanic)
assert series('Timing')[0]['previousId']==plain['id']
large = call(service,dict(plan,reference='Overflow',repeatDays='5'),mechanic,201)
call(meter,dict(reading,value='999999999'),mechanic,201)
assert call(finish,dict(done,id=large['id']),mechanic,409)['error']=='follow_up_conflict'
assert not series('Overflow')[0]['outcome']
# Loan history and mutations require an independent, organization-scoped permission.
issue, give_back = 'fleet/plates', 'fleet/plates/return'
call('roles',dict(id='dealer',permissions=['fleet.vehicles.read','fleet.plates.manage'],scope='own'),x)
call('users',dict(id='dealer',password=pw,roles=['dealer'],organization='depot',active=True),x)
dealer = login(a,'dealer')
assert not call(query,token=dealer)['writable']
office = call(vehicles,dict(body,number='VAN3',organization='office'),x,201)
loan = dict(vehicle=v['id'],plate=' mü-06 123 ',trip='Drive A')
call(issue,loan,read_key,403)
call(issue,loan,mechanic,403)
call(issue,loan,y,403)
call(issue,dict(loan,vehicle=office['id']),dealer,403)
for bad in ('---','<abc>','A'*17):
    call(issue,dict(loan,plate=bad),dealer,422)
call(issue,dict(loan,trip='A'*81),dealer,422)
stock = 'fleet/plates/stock'
reg = dict(vehicle=v['id'],plate=loan['plate'],action='register')
call(issue,loan,dealer,409)
call(stock,reg,read_key,403)
call(stock,reg,mechanic,403)
call(stock,reg,y,403)
call(stock,dict(reg,vehicle=office['id']),dealer,403)
call(stock,reg,dealer)
call(stock,dict(reg,plate='MÜ06123'),dealer,409)
call(stock,dict(reg,vehicle=other['id']),y)
call(stock,dict(reg,plate='B-06199'),dealer)
call(stock,dict(reg,plate='B-06124'),dealer)
assert not call(query,token=read_key)['stock']
assert not call(service+'?vehicle='+office['id'],token=x)['stock']
call(issue,dict(loan,vehicle=office['id']),x,409)
call(stock,dict(reg,action='disable'),dealer)
call(issue,loan,dealer,409)
call(stock,dict(reg,action='enable'),dealer)
ticket = call(issue,loan,dealer,201)
call(stock,dict(reg,action='disable'),dealer,409)
info = call(query,token=dealer)
assert info['plateManager'] and info['loans'][0]['plate']=='MÜ06123'
assert info['loans'][0]['trip']==loan['trip'] and not info['loans'][0]['returned']
assert not call(query,token=mechanic)['loans']
call(issue,dict(loan,vehicle=second['id'],plate='MÜ06123'),dealer,409)
call(issue,dict(loan,plate='B-06124'),dealer,409)
call(issue,dict(loan,vehicle=other['id']),y,201)
receipt = dict(vehicle=v['id'],id=ticket['id'])
call(give_back,receipt,read_key,403)
call(give_back,receipt,y,403)
call(give_back,dict(receipt,vehicle=second['id']),dealer,409)
call(give_back,receipt,dealer)
assert call(query,token=dealer)['loans'][0]['returned']
with ThreadPoolExecutor(max_workers=2) as pool:
    codes=sorted(pool.map(lambda i: attempt(i,issue,loan),range(2)))
    assert codes==[201,409], codes
call(give_back,receipt,dealer,409)
current, previous = call(query,token=dealer)['loans']
assert not current['returned'] and previous['id']==receipt['id']
call(give_back,dict(receipt,id=current['id']),dealer)
call(issue,dict(loan,vehicle=second['id']),dealer,201)
# Minute windows share the existing vehicle exclusion with full-day assignments.
drives, dispatch = 'fleet/drives', 'fleet/drives/issue'
day = (date.fromisoformat(today)+timedelta(days=7)).isoformat()
drive = dict(vehicle=v['id'],destination='depot',reference='T-18',date=day,begins='09:00',until='10:00')
planner = login(a,'planner')
call(drives,drive,read_key,403)
call(drives,drive,y,403)
call(drives,dict(drive,destination='office'),planner,403)
for bad in (dict(begins='9:00'),dict(until='09:00'),dict(until='24:01'),dict(begins='08:65'),
            dict(reference=' '),dict(date='2000-01-01')):
    call(drives,dict(drive,**bad),planner,422)
with ThreadPoolExecutor(max_workers=2) as pool:
    assert sorted(pool.map(lambda i: attempt(i,drives,drive),range(2)))==[201,409]
booked, = check(planner,day,day)['items']
assert booked['reference']=='T-18' and booked['begins']=='09:00' and not booked['canIssue']
hidden, = check(read_key,day,day)['items']
assert not hidden['id'] and 'reference' not in hidden
call(drives,dict(drive,begins='09:59',until='11:00'),planner,409)
adjacent = call(drives,dict(drive,begins='10:00',until='11:00'),planner,201)
whole = dict(data,starts=day,ends=day)
call(assignments,whole,x,409)
link = dict(vehicle=v['id'],destination='depot',id=booked['id'],plate='B-06199')
call(dispatch,link,x,409)
for item in (booked,adjacent):
    call(cancel,dict(vehicle=v['id'],destination='depot',id=item['id']),planner)
call(assignments,whole,x,201)
call(drives,drive,planner,409)

# Reserve independently of the vehicle exclusion. Adjacent windows can share a plate.
later = (date.fromisoformat(day)+timedelta(days=1)).isoformat()
future = dict(drive,date=later,plate='b-06 199')
call(drives,future,planner,403)
call(drives,dict(future,plate='MÜ06123'),x,409)
call(drives,dict(future,plate='UNKNOWN'),x,409)
competitors = [future,dict(future,vehicle=second['id'],plate='B06199')]
with ThreadPoolExecutor(max_workers=2) as pool:
    codes=list(pool.map(lambda d: attempt(0,drives,d),competitors))
assert sorted(codes)==[201,409], codes
winner = competitors[codes.index(201)]['vehicle']
def drive_rows(vehicle):
    return call(assignments+'?vehicle='+vehicle+'&starts='+later+'&ends='+later,token=x)['items']
reserved, = drive_rows(winner)
assert reserved['plate']=='B06199'
assert not drive_rows(competitors[codes.index(409)]['vehicle'])
assert any(p==dict(plate='B06199',status='reserved') for p in call(query,token=dealer)['stock'])
call(stock,dict(reg,plate='B06199',action='disable'),dealer,409)
call(issue,dict(loan,plate='B06199'),dealer,409)
adj = call(drives,dict(future,begins='10:00',until='11:00'),x,201)
for car,item in [(winner,reserved),(v['id'],adj)]:
    call(cancel,dict(vehicle=car,destination='depot',id=item['id']),x)
assert any(p==dict(plate='B06199',status='available') for p in call(query,token=dealer)['stock'])

# A direct loan and advance reservation cannot both win.
with ThreadPoolExecutor(max_workers=2) as pool:
    race=list(pool.map(lambda op: attempt(0,*op),[(drives,future),(issue,dict(loan,plate='B06199'))]))
assert sorted(race)==[201,409], race
if race[0]==201:
    call(cancel,dict(vehicle=v['id'],destination='depot',id=drive_rows(v['id'])[0]['id']),x)
else:
    call(give_back,dict(receipt,id=call(query,token=dealer)['loans'][0]['id']),dealer)

# Only a live booking with both permissions can issue a linked dealer plate.
active = call(drives,dict(drive,date=today,begins='00:00',until='24:00',plate='B06199'),x,201)
link['id']=active['id']
call(give_back,dict(vehicle=second['id'],id=call(service+'?vehicle='+second['id'],token=dealer)['loans'][0]['id']),dealer)
walk_in = call(drives,dict(drive,vehicle=second['id'],date=today,begins='00:00',until='24:00'),planner,201)
walk_link = dict(link,vehicle=second['id'],id=walk_in['id'])
call(dispatch,walk_link,x,409)
walk_loan = call(dispatch,dict(walk_link,plate='B06124'),x,201)
call(give_back,dict(vehicle=second['id'],id=walk_loan['id']),dealer)
call(dispatch,link,planner,403)
call(dispatch,link,dealer,403)
call(dispatch,link,y,403)
call(dispatch,dict(link,destination='office'),x,409)
call(dispatch,dict(link,plate='MÜ06123'),x,409)
call(dispatch,dict(link,plate='B06124'),x,409)
with ThreadPoolExecutor(max_workers=2) as pool:
    assert sorted(pool.map(lambda i: attempt(i,dispatch,link),range(2)))==[201,409]
issued = call(query,token=dealer)['loans'][0]
assert issued['trip']=='T-18' and issued['plate']=='B06199'
assert check(planner,today,today)['items'][0]['plate']==''
assert check(x,today,today)['items'][0]['loanState']=='issued'
call(cancel,dict(vehicle=v['id'],destination='depot',id=active['id']),x,409)
call(give_back,dict(receipt,id=issued['id']),dealer)
assert check(x,today,today)['items'][0]['loanState']=='returned'
call(dispatch,link,x,409)
call('modules', {'id':'fleet','enabled':False}, x)
call(query, token=x, expected=403)
call(vehicles, token=x, expected=403)
call(assignments, data, x, 403)
call(issue,loan,dealer,403)
call(stock,reg,dealer,403)
print('Fleet permissions, isolation, inclusive dates, concurrent reservations and cancellation passed')
