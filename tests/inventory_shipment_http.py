"""Native end-to-end sales reservation/shipment checks; disposable database only."""
import os, pathlib, time, urllib.parse
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
if not os.environ.get('NEKO_PG_DSN'):
    print('shipment HTTP: PostgreSQL required, skipped'); raise SystemExit(0)
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
s=login('system'); tenant='ship-'+uuid.uuid4().hex[:8]
call('tenants',{'id':tenant,'name':tenant,'password':pw,'create':True},s)
x=login(tenant)
c=call('customers',{'name':'Shipment customer','organization':'','kind':'person','role':'customer'},x,201)
p=call('products',{'id':'','name':'Shipment part','organization':'','kind':'goods','unit':'EA','version':0},x,201)
call('product-prices',{'id':'','product':p['id'],'kind':'sales','currency':'EUR','amountMinor':100,'minimum':1,'starts':0,'ends':0,'version':0},x,201)
w=call('warehouses',{'name':'Warehouse','organization':''},x,201)
l=call('storage-locations',{'warehouseId':w['id'],'parentId':'','name':'Bin','kind':'bin'},x,201)
stock={'warehouseId':w['id'],'locationId':l['id'],'product':p['id'],'quantity':10,'reason':'test','requestKey':'initial'}
call('stock-movements',stock,x,201)
q=urllib.parse.urlencode({'warehouse':w['id'],'location':l['id']})
def balance(expected):
    row=next(i for i in call('stock-balances?'+q,token=x) if i['product']==p['id'])
    assert tuple(row[k] for k in ('quantity','reserved','available'))==expected,row

o=call('sales-orders',{'customer':c['id'],'currency':'EUR','shippingAddress':'Test address','lines':[{'product':p['id'],'quantity':12}]},x,201)
call('sales-orders/transition',{'id':o['id'],'status':'released','reason':'','version':o['version']},x)
path='sales-deliveries?'+urllib.parse.urlencode({'order':o['id']})
def create(n):return call('sales-deliveries',{'orderId':o['id'],'lines':[{'lineNo':1,'quantity':n}]},x,201)
def current(d):return next(i for i in call(path,token=x)['items'] if i['id']==d['id'])
def transition(d,status,expected=200,reserve=False):
    body={'orderId':o['id'],'id':d['id'],'status':status,'version':d['version'],'reason':'test cancellation' if status=='cancelled' else ''}
    if reserve:body['reservationTargets']=[{'lineNo':1,'warehouseId':w['id'],'locationId':l['id']}]
    return call('sales-deliveries/transition',body,x,expected)
balance(('10','0','10'))
d=create(4);transition(d,'released',reserve=True);balance(('10','4','6'))
transition(d,'released',409,reserve=True);balance(('10','4','6'))
e=create(7);transition(e,'released',409,reserve=True);balance(('10','4','6'))
transition(current(e),'cancelled');transition(current(d),'cancelled');balance(('10','0','10'))
f=create(6);transition(f,'released',reserve=True);balance(('10','6','4'))
transition(current(f),'shipped')
for attempt in range(80):
    row=next(i for i in call('stock-balances?'+q,token=x) if i['product']==p['id'])
    if (row['quantity'],row['reserved'])==('4','0'):break
    assert (row['quantity'],row['reserved'])==('10','6'),row
    call('events/dispatch',{},x);time.sleep(.1)
else:raise AssertionError('shipment not booked')
for _ in range(3):call('events/dispatch',{},x)
balance(('4','0','4'))
rows=call('stock-movements?'+q,token=x)['items']
assert len(rows)==2,rows
assert sum(r['deliveryId']==f['id'] and r['deliveryLine']==1 and r['quantity']=='-6' for r in rows)==1,rows
print('shipment HTTP: reservation, conflict, cancellation, dispatch and ledger passed')
