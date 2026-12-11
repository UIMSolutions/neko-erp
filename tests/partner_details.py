"""Disposable PostgreSQL HTTP tests; SQLite reports feature disabled."""
import os,pathlib,urllib.parse
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
if not os.environ.get('NEKO_PG_DSN'):
    assert not call('partner-details?partner=none&kind=address',token=login('system'))['enabled']
    print('SQLite details disabled as expected');raise SystemExit
s=login('system');suffix=uuid.uuid4().hex[:8];a='da-'+suffix;b='db-'+suffix
for t in (a,b):call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(a);y=login(b)
call('organizations',{'id':'sales','name':'Sales','parent':'','active':True},x)
call('organizations',{'id':'other','name':'Other','parent':'','active':True},x)
p=call('customers',{'name':'Partner','organization':'sales'},x,201)['id']
q='partner-details?partner='+urllib.parse.quote(p)+'&kind=address'
body=dict(id='',partner=p,kind='address',category='billing',name='HQ',street='Main 1',postal='12345',city='Berlin',country='DE',email='',phone='',channel='',version=1)
call('partner-details',body,y,403);call(q,token=y,expected=403)
d=call('partner-details',body,x,201);assert d['version']==1
assert call(q,token=x)['items'][0]['id']==d['id']
assert call('partner-details',dict(d,street='Main 2'),x)['version']==2
call('partner-details',d,x,409)
call('partner-details',dict(body,country='D'),x,422)
contact=dict(body,kind='contact',category='general',name='Ada',street='',postal='',city='',country='',email='ada@example.test',channel='email')
assert call('partner-details',contact,x,201)['kind']=='contact'
call('roles',{'id':'reader','permissions':['crm.customers.read'],'scope':'tenant'},x)
call('roles',{'id':'detail','permissions':['crm.addresses.read','crm.addresses.manage'],'scope':'own'},x)
call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'sales','active':True},x)
z=login(a,'reader');call(q,token=z,expected=403)
call('users',{'id':'scoped','password':pw,'roles':['reader','detail'],'organization':'other','active':True},x)
w=login(a,'scoped');call(q,token=w,expected=403);call('partner-details',body,w,403)
print('partner detail HTTP isolation, validation and conflict tests passed')
