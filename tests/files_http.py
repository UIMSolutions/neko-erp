"""Native file storage checks; disposable database only."""
import hashlib, http.client, os, pathlib, urllib.parse
assert os.environ.get('NEKO_DISPOSABLE_TEST_DB') == '1'
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='file-a-'+suffix; b='file-b-'+suffix
for tenant in (a,b): call('tenants',{'id':tenant,'name':tenant,'password':pw,'create':True},s)
x=login(a); y=login(b)
def query(kind,owner,name=None):
    return 'files?'+urllib.parse.urlencode({'ownerType':kind,'ownerId':owner,**({'name':name} if name is not None else {})})
if not os.environ.get('NEKO_PG_DSN'):
    call(query('crm.partner','x'),token=x,expected=409)
    print('files HTTP: PostgreSQL required, unavailable state checked'); raise SystemExit(0)
def upload(path,data,token,expected=201,headers=None):
    # Keep-alive like a browser: urllib sends "Connection: close" and would miss early refusals.
    url=urllib.parse.urlsplit(base+path); c=http.client.HTTPConnection(url.hostname,url.port,timeout=60)
    c.request('POST',url.path+('?'+url.query if url.query else ''),data,{'Content-Type':'application/octet-stream',**({'Authorization':'Bearer '+token} if token else {}),**(headers or {})})
    r=c.getresponse(); status,body=r.status,json.load(r); c.close()
    assert status==expected,(path,status,body)
    return body
def fetch(ticket,expected=200):
    try:
        with urllib.request.urlopen(base+'files/content?ticket='+ticket,timeout=60) as r: status,body,headers=r.status,r.read(),r.headers
    except urllib.error.HTTPError as e: status,body,headers=e.code,e.read(),e.headers
    assert status==expected,(status,body[:200])
    return body,headers
call('organizations',{'id':'sales','name':'Sales','parent':'','active':True},x)
call('organizations',{'id':'other','name':'Other','parent':'','active':True},x)
p=call('customers',{'name':'Partner','organization':'sales'},x,201)
q=call('customers',{'name':'Hidden','organization':'other'},x,201)
pdf=b'%PDF-1.7\n'+os.urandom(3*1024*1024)  # larger than the JSON limit
f=upload(query('crm.partner',p['id'],'../Angebot Müller.pdf'),pdf,x)
assert f['name']=='Angebot Müller.pdf' and f['size']==len(pdf) and f['downloadable'],f
assert f['sha256']==hashlib.sha256(pdf).hexdigest()
# Refusals
upload(query('crm.partner',p['id'],'a.pdf'),pdf,None,401)
upload(query('crm.partner',p['id'],'a.png'),pdf,x,422)
upload(query('crm.partner',p['id'],'a.html'),b'<script>',x,422)
upload(query('crm.partner','missing','a.pdf'),pdf,x,404)
upload(query('iam.user','admin','a.pdf'),pdf,x,422)
upload(query('crm.partner',p['id'],'big.pdf'),b'%PDF-'+bytes(25*1024*1024),x,413)
# The higher server limit must not apply to JSON routes.
upload('customers',b'{"name":"'+b'x'*(3*1024*1024)+b'","organization":""}',x,400,{'Content-Type':'application/json'})
# Download through a single-use ticket
ticket=call('files/ticket',{'id':f['id']},x)['ticket']
body,h=fetch(ticket); assert body==pdf
assert h['Content-Type']=='application/pdf' and h['X-Content-Type-Options']=='nosniff' and 'sandbox' in h['Content-Security-Policy']
assert "filename*=UTF-8''Angebot%20M%C3%BCller.pdf" in h['Content-Disposition'] and h['Content-Disposition'].startswith('attachment')
fetch(ticket,404); fetch('',404); fetch('unknown',404)
# Logging out invalidates outstanding tickets.
x2=login(a); t2=call('files/ticket',{'id':f['id']},x2)['ticket']; call('logout',{},x2); fetch(t2,404)
# Tenant and organization isolation
call('files/ticket',{'id':f['id']},y,404); call(query('crm.partner',p['id']),token=y,expected=404)
call('roles',{'id':'reader','permissions':['crm.customers.read'],'scope':'own'},x)
call('users',{'id':'reader','password':pw,'roles':['reader'],'organization':'sales','active':True},x)
z=login(a,'reader'); hidden=upload(query('crm.partner',q['id'],'h.txt'),b'hidden',x)
r=call(query('crm.partner',p['id']),token=z); assert len(r['items'])==1 and not r['canWrite'] and not r['canHold']
call(query('crm.partner',q['id']),token=z,expected=404); call('files/ticket',{'id':hidden['id']},z,404)
upload(query('crm.partner',p['id'],'a.txt'),b'abc',z,403)
call('files/delete',{'id':f['id'],'version':1},z,403); call('files/hold',{'id':f['id'],'version':1,'hold':True},z,403)
call(query('pim.product','x'),token=z,expected=403)
# A deny grant on the hold permission must be effective.
call('roles',{'id':'holder','permissions':['crm.customers.read','files.hold.manage'],'scope':'tenant'},x)
call('users',{'id':'holder','password':pw,'roles':['holder'],'organization':'sales','active':True},x)
z=login(a,'holder'); assert call(query('crm.partner',p['id']),token=z)['canHold']
call('grants',{'id':'nohold','user':'holder','role':'holder','scope':'tenant','organization':'','effect':'deny','starts':0,'ends':0},x)
call(query('crm.partner',p['id']),token=z,expected=404)
# Hold, delete, restore with optimistic locking
call('files/hold',{'id':f['id'],'version':1,'hold':True},x)
assert call('files/delete',{'id':f['id'],'version':2},x,409)['error']=='legal_hold'
call('files/hold',{'id':f['id'],'version':2,'hold':False},x)
call('files/delete',{'id':f['id'],'version':1},x,409); call('files/delete',{'id':f['id'],'version':3},x)
call('files/ticket',{'id':f['id']},x,404); call('files/restore',{'id':f['id'],'version':4},x)
call('files/delete',{'id':f['id']},x,422)
# Statutory retention of order documents applies to administrators too.
c=call('customers',{'name':'Buyer','organization':'','kind':'person','role':'customer'},x,201)
d=call('products',{'id':'','name':'Part','organization':'','kind':'goods','unit':'EA','version':0},x,201)
call('product-prices',{'id':'','product':d['id'],'kind':'sales','currency':'EUR','amountMinor':100,'minimum':1,'starts':0,'ends':0,'version':0},x,201)
o=call('sales-orders',{'customer':c['id'],'currency':'EUR','shippingAddress':'Test','lines':[{'product':d['id'],'quantity':1}]},x,201)
g=upload(query('sales.order',o['id'],'Bestellung.txt'),'Größe'.encode('latin-1'),x)
r=call(query('sales.order',o['id']),token=x); assert r['retainedUntil']>0 and r['items'][0]['correctable']
# A mistaken upload can be removed shortly after, with a logged reason.
assert call('files/delete',{'id':g['id'],'version':1},x,422)['error']=='reason_required'
call('files/delete',{'id':g['id'],'version':1,'reason':'x'},x,422)
call('files/hold',{'id':g['id'],'version':1,'hold':True},x)
assert call('files/delete',{'id':g['id'],'version':2,'reason':'falscher Auftrag'},x,409)['error']=='legal_hold'
call('files/hold',{'id':g['id'],'version':2,'hold':False},x)
call('files/delete',{'id':g['id'],'version':3,'reason':'falscher Auftrag'},x)
assert any(e['action']=='file.corrected:'+g['id'] and e['outcome']=='falscher Auftrag' and e['actor']=='admin' for e in call('audit?limit=200',token=x))
upload(query('pim.product',d['id'],'data.csv'),b'a;b\n1;2\n',x)
actions={e['action'] for e in call('audit?limit=200',token=x)}
for action in ('uploaded','downloaded','hold_set','hold_released','deleted','restored'): assert 'file.'+action+':'+f['id'] in actions,action
print('files HTTP: upload, types, limits, tickets, isolation, hold, retention, correction and audit passed')
