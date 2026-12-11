"""Disposable integration test, requires running Neko."""
import os,pathlib
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
if not os.environ.get('NEKO_PG_DSN'):
    assert not call('partner-finance?partner=none&kind=bank',token=login('system'))['enabled'];raise SystemExit
s=login('system');suffix=uuid.uuid4().hex[:8];a='fa-'+suffix;b='fb-'+suffix
for tenant in (a,b):call('tenants',{'id':tenant,'name':tenant,'password':pw,'create':True},s)
x=login(a);y=login(b)
call('organizations',{'id':'sales','name':'Sales','parent':'','active':True},x)
p=call('customers',{'name':'Finance test','organization':'sales'},x,201)['id']
d=dict(id='',partner=p,kind='bank',label='Test',value='DE89370400440532013000',bic='',netDays=0,discountDays=0,discountBps=0,version=0)
call('partner-finance',dict(d,value='DE89370400440532013001'),x,422)
r=call('partner-finance',d,x,201);assert r['version']==1
assert call('partner-finance',r,x)['version']==2
call('partner-finance',r,x,409);call('partner-finance',d,y,403)
call('roles',{'id':'limited','permissions':['crm.customers.read'],'scope':'own'},x)
call('users',{'id':'limited','password':pw,'roles':['limited'],'organization':'sales','active':True},x)
z=login(a,'limited');call('partner-finance?partner='+p+'&kind=bank',token=z,expected=403)
print('finance HTTP tests passed')
