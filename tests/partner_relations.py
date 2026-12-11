"""Disposable HTTP integration tests for supplemental roles and business links."""
import os,pathlib
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
if not os.environ.get('NEKO_PG_DSN'):
    assert not call('partner-relations?partner=none',token=login('system'))['enabled']
    raise SystemExit
s=login('system');suffix=uuid.uuid4().hex[:8];a='ra-'+suffix;b='rb-'+suffix
for t in (a,b):call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(a);y=login(b)
for org in ('sales','other'):call('organizations',{'id':org,'name':org,'parent':'','active':True},x)
p=call('customers',{'name':'Source','organization':'sales'},x,201)['id'];q=call('customers',{'name':'Target','organization':'other'},x,201)['id']
role=dict(partner=p,target='',kind='carrier',active=True,starts=0,ends=0,version=0)
assert call('partner-relations',role,x,201)['version']==1
assert call('partner-relations',dict(role,kind='supplier'),x,201)['version']==1
assert len(call('partner-relations?partner='+p,token=x)['items'])==2
call('partner-relations',role,x,409);call('partner-relations',role,y,403)
assert call('partner-relations',dict(role,version=1,active=False),x)['version']==2
link=dict(role,target=q,kind='parent_company',starts=10,ends=20)
assert call('partner-relations',link,x,201)['version']==1
call('partner-relations',dict(link,target=p),x,422)
call('roles',{'id':'limited','permissions':['crm.customers.read','crm.partnerlinks.read','crm.partnerlinks.manage'],'scope':'own'},x)
call('users',{'id':'limited','password':pw,'roles':['limited'],'organization':'sales','active':True},x)
z=login(a,'limited');assert not call('partner-relations?partner='+p+'&mode=links',token=z)['items'];call('partner-relations',dict(link,version=1),z,403)
print('partner relations HTTP tests passed')
