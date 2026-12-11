"""Disposable HTTP integration: dry run, duplicate prevention, scoped export."""
import os,pathlib,csv,io
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='exa-'+suffix;b='exb-'+suffix
for t in (a,b):call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(a);y=login(b)
data='name,organization,kind,role\r\n"=1+1",,organization,customer\r\n"A,B",,person,supplier\r\n'
body={'csv':data,'dryRun':True}
assert [r['status'] for r in call('exchange/import',body,x)['rows']]==['ready','ready']
assert not call('customers',token=x)
assert [r['status'] for r in call('exchange/import',dict(body,dryRun=False),x)['rows']]==['created','created']
assert len(call('customers',token=x))==2
assert all(r['status']=='duplicate' for r in call('exchange/import',body,x)['rows'])
assert len(call('customers',token=x))==2
rows=list(csv.reader(io.StringIO(call('exchange/export',token=x)['csv'])))
assert {r[0] for r in rows[1:]}=={"'=1+1",'A,B'}
assert len(list(csv.reader(io.StringIO(call('exchange/export',token=y)['csv']))))==1
call('roles',{'id':'reader','permissions':['crm.customers.read'],'scope':'tenant'},x)
call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'','active':True},x)
r=login(a,'reader');call('exchange/export',token=r,expected=403)
call('exchange/import',body,r,403)
print('exchange HTTP integration passed')
