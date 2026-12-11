"""Disposable integration test, using helpers from smoke.py via its source prefix."""
import os,pathlib
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='pa-'+suffix;b='pb-'+suffix
for t in (a,b):call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(a);y=login(b)
c=call('customers',{'name':'Partner','organization':'','kind':'person','role':'both'},x,201)
assert c['version']==1 and c['kind']=='person'
body={'id':c['id'],'name':'Updated','kind':'person','role':'supplier','version':1}
call('customers/update',body,y,403)
assert call('customers/update',body,x)['version']==2
call('customers/update',body,x,409)
assert call('customers',token=x)[0]['name']=='Updated'
call('roles',{'id':'reader','permissions':['crm.customers.read'],'scope':'tenant'},x)
call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'','active':True},x)
call('customers/update',dict(body,version=2),login(a,'reader'),403)
print('partner HTTP integration passed')

body=dict(body,version=2,name='Updated',status='archived')
call('customers/update',body,x,422)
body['status']='inactive'
assert call('customers/update',body,x)['status']=='inactive'
body.update(version=3,status='archived')
assert call('customers/update',body,x)['status']=='archived'
call('customers/update',body,x,409)
body.update(version=4,status='active')
call('customers/update',body,x,422)
