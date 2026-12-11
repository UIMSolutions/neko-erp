"""Disposable integration: stock posting, replay, parallel requests and read scopes."""
import os, pathlib, concurrent.futures, threading, urllib.parse
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='inv-a-'+suffix; b='inv-b-'+suffix
for tenant in (a,b): call('tenants',{'id':tenant,'name':tenant,'password':pw,'create':True},s)
x=login(a); y=login(b)
if not os.environ.get('NEKO_PG_DSN'):
    call('warehouses',token=x,expected=409)
    call('stock-movements',token=x,expected=409)
else:
    p=call('products',{'id':'','name':'Bolt','organization':'','kind':'goods','unit':'EA','version':0},x,201)
    w=call('warehouses',{'name':'Warehouse','organization':''},x,201)
    l=call('storage-locations',{'warehouseId':w['id'],'parentId':'','name':'Bin','kind':'bin'},x,201)
    body={'warehouseId':w['id'],'locationId':l['id'],'product':p['id'],'quantity':10,'reason':'test','requestKey':'first'}
    first=call('stock-movements',body,x,201)
    assert call('stock-movements',body,x,201)==first
    call('stock-movements',dict(body,quantity=11),x,409)
    call('stock-movements',body,y,403)
    query=urllib.parse.urlencode({'warehouse':w['id'],'location':l['id']})
    balances='stock-balances?'+query; history='stock-movements?'+query
    assert call(balances,token=x)[0]['quantity']=='10'
    call(history,token=y,expected=403)
    # Separate HTTP requests start together. Database-level parallel test is separate.
    barrier=threading.Barrier(2)
    def race(key):
        barrier.wait(timeout=10)
        try: return call('stock-movements',dict(body,quantity=-7,requestKey=key),x,201)
        except AssertionError as e:
            if e.args and isinstance(e.args[0],tuple) and e.args[0][1]==409: return None
            raise
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        results=list(pool.map(race,['race-a','race-b']))
    assert sum(r is not None for r in results)==1,results
    assert call(balances,token=x)[0]['quantity']=='3'
    page=call(history+'&limit=1',token=x); assert len(page['items'])==1 and page['nextId']
    page2=call(history+'&limit=1&'+urllib.parse.urlencode({'cursorId':page['nextId'],'cursorTime':page['nextTime']}),token=x)
    assert len(page2['items'])==1 and page2['items'][0]['id']!=page['items'][0]['id'] and not page2['nextId']
    call(history+'&limit=0',token=x,expected=422)
    for path in ('stock-balances','storage-locations'):
        call(path,token=x,expected=422)
        call(path+'?warehouse=%00&location='+l['id'],token=x,expected=422)
        call(path+'?warehouse='+('x'*65)+'&location='+l['id'],token=x,expected=422)
    call('roles',{'id':'reader','permissions':['inventory.stock.read','inventory.warehouses.read','inventory.locations.read','pim.products.read'],'scope':'tenant'},x)
    call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'','active':True},x)
    z=login(a,'reader'); assert len(call(history,token=z)['items'])==2
    call('stock-movements',body,z,403)
print('inventory HTTP integration passed')
