"""Disposable PIM HTTP integration (requires built server)."""
import os,pathlib
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB')=='1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='pim-a-'+suffix;b='pim-b-'+suffix
for t in (a,b):call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(a);y=login(b)
body={'id':'','name':'Bolt','organization':'','kind':'goods','unit':'EA','version':0}
if not call('products',token=x)['enabled']:
    call('products',body,x,409)
else:
    p=call('products',body,x,201);q=call('products',body,y,201)
    assert p['number']==q['number']=='ART-1'
    update=dict(body,id=p['id'],version=1,name='Bolt M8')
    call('products',update,y,403)
    assert call('products',update,x)['version']==2
    call('products',update,x,409)
    call('products',dict(update,version=2,status='archived'),x,422)
    call('products',dict(update,version=2,unit='KG'),x,422)
    assert call('products',dict(update,version=2,status='inactive'),x)['version']==3
    assert call('products',dict(update,version=3,status='archived'),x)['version']==4
    call('products',dict(update,version=4,name='Forbidden'),x,422)
    assert call('products',dict(update,version=4,status='inactive'),x)['version']==5
    call('products',dict(body,unit='bad'),x,422)
    call('roles',{'id':'reader','permissions':['pim.products.read'],'scope':'tenant'},x)
    call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'','active':True},x)
    z=login(a,'reader');assert call('products',token=z)['items'][0]['name']=='Bolt M8'
    call('products',body,z,403)
print('PIM HTTP integration passed')
