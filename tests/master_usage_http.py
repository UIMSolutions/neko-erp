"""Disposable PostgreSQL integration: administrative where-used report."""
import os, pathlib
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='usage-a-'+suffix; b='usage-b-'+suffix
for tenant in (a,b): call('tenants',{'id':tenant,'name':tenant,'password':pw,'create':True},s)
x=login(a); y=login(b)
if not os.environ.get('NEKO_PG_DSN'):
    call('master-usage',{'kind':'product','id':'example'},x,409)
    print('Master usage HTTP: PostgreSQL required on SQLite')
    raise SystemExit(0)
p=call('products',{'id':'','name':'Usage test','organization':'','kind':'goods','unit':'EA','version':0},x,201)
body={'kind':'product','id':p['id']}
def report():
    r=call('master-usage',body,x)
    assert r['complete'] is False and r['deletionAllowed'] is False
    return {(i['relation'],i['field']):int(i['count']) for i in r['items']}
assert report()[('inventory_movements','product')]==0
w=call('warehouses',{'name':'Usage warehouse','organization':''},x,201)
l=call('storage-locations',{'warehouseId':w['id'],'parentId':'','name':'Bin','kind':'bin'},x,201)
call('stock-movements',{'warehouseId':w['id'],'locationId':l['id'],'product':p['id'],'quantity':5,'reason':'usage test','requestKey':'usage'},x,201)
assert report()[('inventory_movements','product')]==1
c=call('customers',{'name':'Usage partner','organization':''},x,201)
r=call('master-usage',{'kind':'partner','id':c['id']},x)
assert r['items'] and r['deletionAllowed'] is False
call('master-usage',body,y,403)
call('master-usage',body,expected=401)
call('master-usage',{'kind':'invalid','id':p['id']},x,400)
call('roles',{'id':'reader','permissions':['pim.products.read'],'scope':'tenant'},x)
call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'','active':True},x)
call('master-usage',body,login(a,'reader'),403)
print('Master usage HTTP: direct stock reference, partner report, tenant isolation, admin authorization and no deletion passed')
