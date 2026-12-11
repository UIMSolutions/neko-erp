"""Disposable HTTP integration for the standalone calculation use case."""
import os,pathlib
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); t='calc-'+uuid.uuid4().hex[:8]
call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(t)
b={'unitMinor':'1000','quantity':'3','discountBps':'1000','taxBps':'1900'}
assert call('sales-calculation',b,x)=={'subtotal':'3000','discount':'300','net':'2700','tax':'513','gross':'3213'}
call('sales-calculation',dict(b,discountBps='10001'),x,422)
call('sales-calculation',dict(b,quantity='0'),x,422)
call('roles',{'id':'reader','permissions':['sales.orders.read'],'scope':'tenant'},x)
call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'','active':True},x)
call('sales-calculation',b,login(t,'reader'),403)
print('calculation HTTP integration passed')
