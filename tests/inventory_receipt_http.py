"""Disposable integration: actual receipt posting and stock journal through the API."""
import os, pathlib, time, urllib.parse
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
if not os.environ.get('NEKO_PG_DSN'):
    print('receipt inventory HTTP: PostgreSQL required, skipped'); raise SystemExit(0)
exec((pathlib.Path(__file__).with_name('smoke.py')).read_text().split("s=login('system')")[0])
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='gr-a-'+suffix; b='gr-b-'+suffix
for tenant in (a,b): call('tenants',{'id':tenant,'name':tenant,'password':pw,'create':True},s)
x=login(a); y=login(b)
supplier=call('customers',{'name':'Supplier','organization':'','kind':'person','role':'supplier'},x,201)
products=[]
for name in ('Bolt','Nut'):
    p=call('products',{'id':'','name':name,'organization':'','kind':'goods','unit':'EA','version':0},x,201)
    products.append(p)
    call('product-suppliers',{'id':'','product':p['id'],'partner':supplier['id'],'sku':name,'leadDays':1,'minimum':1,'version':0},x,201)
    call('product-prices',{'id':'','product':p['id'],'kind':'purchase','currency':'EUR','amountMinor':100,'minimum':1,'starts':0,'ends':0,'version':0},x,201)
w=call('warehouses',{'name':'Warehouse','organization':''},x,201)
l=call('storage-locations',{'warehouseId':w['id'],'parentId':'','name':'Bin','kind':'bin'},x,201)
z=call('storage-locations',{'warehouseId':w['id'],'parentId':'','name':'Zone','kind':'zone'},x,201)
o=call('purchase-orders',{'supplier':supplier['id'],'currency':'EUR','lines':[{'product':p['id'],'quantity':10} for p in products]},x,201)
call('purchase-orders/transition',{'id':o['id'],'status':'released','reason':'','version':o['version']},x)
r=call('purchase-receipts',{'orderId':o['id'],'lines':[{'lineNo':1,'quantity':4},{'lineNo':2,'quantity':7}]},x,201)
body={'orderId':o['id'],'id':r['id'],'status':'posted','version':r['version'],'reason':'','warehouseId':w['id'],'locationId':l['id']}
call('purchase-receipts/transition',{k:v for k,v in body.items() if k!='locationId'},x,400)
call('purchase-receipts/transition',dict(body,locationId=z['id']),x,409)
call('purchase-receipts/transition',body,y,403)
rights=['purchase.receipts.read','purchase.receipts.post','purchase.orders.read']
call('roles',{'id':'receiver','permissions':rights,'scope':'tenant'},x)
call('users',{'id':'receiver','password':pw,'roles':['receiver'],'organization':'','active':True},x)
receiver=login(a,'receiver')
call('purchase-receipts/transition',body,receiver,403)
call('purchase-receipts/transition',body,x)
call('purchase-receipts/transition',body,x,409)
query='purchase-receipts?order='+urllib.parse.quote(o['id'])
# Drain the real dispatcher, even if the worker has already processed some events.
for attempt in range(40):
    row=next(i for i in call(query,token=x)['items'] if i['id']==r['id'])
    if row['inventoryStatus']=='posted':break
    assert row['inventoryStatus']=='pending',row
    call('events/dispatch',{},x)
    time.sleep(.1)
else: raise AssertionError('receipt not posted to stock')
for _ in range(3):call('events/dispatch',{},x)
stockquery=urllib.parse.urlencode({'warehouse':w['id'],'location':l['id']})
assert {v['product']:v['quantity'] for v in call('stock-balances?'+stockquery,token=x)}=={products[0]['id']:'4',products[1]['id']:'7'}
assert len(call('stock-movements?'+stockquery,token=x)['items'])==2
call('stock-movements?'+stockquery,token=y,expected=403)
# Cancellation releases remaining receipt allocation, but creates no stock.
r2=call('purchase-receipts',{'orderId':o['id'],'lines':[{'lineNo':1,'quantity':2}]},x,201)
call('purchase-receipts/transition',{'orderId':o['id'],'id':r2['id'],'status':'cancelled','version':r2['version'],'reason':'test'},x)
assert next(i for i in call(query,token=x)['items'] if i['id']==r2['id'])['inventoryStatus']=='not_linked'
assert len(call('stock-movements?'+stockquery,token=x)['items'])==2
print('receipt inventory HTTP: multi-line posting, target and permission checks, replay conflict, tenant scope and cancellation passed')

# Test-only database controls deliberately replay the exact event and cause a failure
# on the SECOND line. Run only on the already asserted disposable database.
import subprocess

def sql(statement, check=True):
    return subprocess.run(['psql','-X','-qAt','-v','ON_ERROR_STOP=1','-v','VERBOSITY=verbose','-d',os.environ['NEKO_PG_DSN']],
        input=f"BEGIN; SET LOCAL neko.tenant_id='{a}'; {statement} COMMIT;",
        text=True,capture_output=True,timeout=20,check=check)

def value(statement): return sql(statement).stdout.strip()

def drain_until(predicate):
    for _ in range(40):
        if predicate(): return
        call('events/dispatch',{},x);time.sleep(.1)
    raise AssertionError('dispatcher condition not reached')

rid=r['id']
# Confirm actual origin references, then deliver exactly the same event again.
ledger=call('stock-movements?'+stockquery,token=x)['items']
assert {(m['receiptId'],m['receiptLine']) for m in ledger}=={(rid,1),(rid,2)}
original_ids={m['id'] for m in ledger}
eid=value(f"SELECT event_id FROM inventory_receipt_targets WHERE tenant='{a}' AND receipt_id='{rid}';")
assert eid
sql(f"UPDATE neko_outbox SET published_at=NULL,next_attempt_at=now(),attempts=0,failed_at=NULL WHERE tenant='{a}' AND id='{eid}';")
drain_until(lambda: value(f"SELECT (published_at IS NOT NULL)::text FROM neko_outbox WHERE tenant='{a}' AND id='{eid}';")=='true')
assert {m['id'] for m in call('stock-movements?'+stockquery,token=x)['items']}==original_ids
assert value(f"SELECT count(*) FROM neko_event_receipts WHERE tenant='{a}' AND event_id='{eid}';")=='1'

# Use a separate bin for a deliberate movement-number collision. Because the
# second receipt line fails, its first line, audit and allocated numbers must roll back.
l2=call('storage-locations',{'warehouseId':w['id'],'parentId':'','name':'Test collision bin','kind':'bin'},x,201)
last=int(value(f"SELECT last_value FROM neko_number_ranges WHERE tenant='{a}' AND range_key='inventory_movement';"))
collision=last+2
sql(f"INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created) VALUES('{a}','collision-fixture','SM-{collision}','{w['id']}','{l2['id']}','{products[0]['id']}','Bolt','EA',1,'disposable collision fixture',1);")
r3=call('purchase-receipts',{'orderId':o['id'],'lines':[{'lineNo':1,'quantity':2},{'lineNo':2,'quantity':2}]},x,201)
rid3=r3['id']
call('purchase-receipts/transition',dict(body,id=rid3,version=r3['version']),x)
eid3=value(f"SELECT event_id FROM inventory_receipt_targets WHERE tenant='{a}' AND receipt_id='{rid3}';")
drain_until(lambda: int(value(f"SELECT attempts FROM neko_outbox WHERE tenant='{a}' AND id='{eid3}';"))>=1)
assert value(f"SELECT count(*) FROM inventory_movements WHERE tenant='{a}' AND receipt_id='{rid3}';")=='0'
assert int(value(f"SELECT last_value FROM neko_number_ranges WHERE tenant='{a}' AND range_key='inventory_movement';"))==last
assert {m['id'] for m in call('stock-movements?'+stockquery,token=x)['items']}==original_ids
# Accelerate the final retry in this disposable fixture instead of sleeping 120 seconds.
sql(f"UPDATE neko_outbox SET attempts=4,next_attempt_at=now() WHERE tenant='{a}' AND id='{eid3}';")
drain_until(lambda: value(f"SELECT (failed_at IS NOT NULL)::text FROM neko_outbox WHERE tenant='{a}' AND id='{eid3}';")=='true')
assert next(i for i in call(query,token=x)['items'] if i['id']==rid3)['inventoryStatus']=='failed'
assert value(f"SELECT count(*) FROM inventory_movements WHERE tenant='{a}' AND receipt_id='{rid3}';")=='0'
# Move the number range past the intentional collision and use the actual retry API.
sql(f"UPDATE neko_number_ranges SET last_value={collision} WHERE tenant='{a}' AND range_key='inventory_movement';")
call('events/retry',{'id':eid3},x)
drain_until(lambda: next(i for i in call(query,token=x)['items'] if i['id']==rid3)['inventoryStatus']=='posted')
assert {v['product']:v['quantity'] for v in call('stock-balances?'+stockquery,token=x)}=={products[0]['id']:'6',products[1]['id']:'9'}
assert len(call('stock-movements?'+stockquery,token=x)['items'])==4
assert value(f"SELECT count(*) FROM audit_events a JOIN inventory_receipt_targets t ON t.tenant=a.tenant AND t.correlation=a.correlation WHERE t.tenant='{a}' AND t.receipt_id='{rid3}' AND a.action='inventory.movement.posted' AND a.phase='business';")=='2'
# DB source guard: a linked movement with the wrong source amount cannot commit.
bad=sql(f"INSERT INTO inventory_movements(tenant,id,number,warehouse_id,location_id,product,product_name,unit,quantity,reason,created,receipt_id,receipt_line) VALUES('{a}','bad-source','SM-invalid','{w['id']}','{l['id']}','{products[0]['id']}','Bolt','EA',999,'wrong',1,'{rid}',1);",False)
assert bad.returncode==3 and '23514' in bad.stderr,bad.stderr
print('receipt inventory native replay and second-line rollback, failed status and retry checks passed')
