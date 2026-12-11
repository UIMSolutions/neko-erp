"""Disposable HTTP integration for exact unit conversion."""
import os,pathlib
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); t='units-'+uuid.uuid4().hex[:8]
call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(t)
assert len(call('units',token=x))==11
body={'from':'KG','to':'G','numerator':'3','denominator':'2'}
assert call('units/convert',body,x)=={'numerator':'1500','denominator':'1'}
assert call('units/convert',dict(body,**{'from':'MIN','to':'H','numerator':'1','denominator':'1'}),x)=={'numerator':'1','denominator':'60'}
call('units/convert',dict(body,to='L'),x,422)
call('units/convert',dict(body,denominator='0'),x,422)
call('roles',{'id':'reader','permissions':['pim.products.read'],'scope':'tenant'},x)
call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'','active':True},x)
z=login(t,'reader');call('units',token=z,expected=403)
print('units HTTP integration passed')
