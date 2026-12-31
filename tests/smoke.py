"""Run against a fresh local server; uses disposable test data."""
from http_retry import open_request
import json, os, urllib.request, urllib.error, uuid
from test_target import test_base_url
base = test_base_url() + '/api/v1/'
pw=os.environ['NEKO_ADMIN_PASSWORD']
def call(path, body=None, token=None, expected=200):
    req=urllib.request.Request(base+path, data=None if body is None else json.dumps(body).encode(),headers={'Content-Type':'application/json', **({'Authorization':'Bearer '+token} if token else {})})
    try:
        with open_request(req, retry_login=(path == "login" and expected == 200)) as r: status,data=r.status,json.load(r)
    except urllib.error.HTTPError as e: status,data=e.code,json.load(e)
    assert status==expected,(path,status,data)
    return data
def login(t,u='admin',p=pw):return call('login',{'tenant':t,'user':u,'password':p})['token']
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='a-'+suffix;b='b-'+suffix
for t in (a,b):call('tenants',{'id':t,'name':t,'password':pw,'create':True},s)
x=login(a);y=login(b)
call('organizations',{'id':'root','name':'Root','parent':'','active':True},x)
call('organizations',{'id':'child','name':'Child','parent':'root','active':True},x)
call('organizations',{'id':'root','name':'Root','parent':'child','active':True},x,422)
assert call('organizations',token=y)==[]
for r,p in [('read',['crm.customers.read']),('mods',['modules.read'])]:call('roles',{'id':r,'permissions':p,'scope':'own'},x)
call('roles',{'id':'escalate','permissions':['iam.users.manage'],'scope':'tenant'},x,422)
call('users',{'id':'tester','password':pw,'roles':['read','mods'],'organization':'child','active':True},x)
z=login(a,'tester');assert set(call('me',token=z)['permissions'])=={'crm.customers.read','modules.read'}
# Only the caller's other live sessions on this instance are revocable.
security = 'me/security'
revoke = 'me/sessions/revoke-others'
call(security, expected=401)
call(revoke, {}, expected=401)
limits = {'minimumPasswordBytes': 12, 'maximumPasswordBytes': 256}
assert call(security, token=z) == dict(limits, otherSessions=0)
peer = login(a, 'tester')
second_peer = login(a, 'tester')
assert call(security, token=z) == dict(limits, otherSessions=2)
assert call(revoke, {}, z) == {'revoked': 2}
call(security, token=peer, expected=401)
call(revoke, {}, second_peer, 401)
assert call(revoke, {}, z) == {'revoked': 0}
assert call(security, token=z) == dict(limits, otherSessions=0)
# Identical admin names in two tenants, and a different user in tenant a.
other_admin = login(a)
assert call(revoke, {}, x) == {'revoked': 1}
call('me', token=other_admin, expected=401)
assert call('me', token=y)['tenant'] == b
assert call('me', token=z)['user'] == 'tester'
call('customers',{'name':'Forbidden','organization':'child'},z,403)
call('customers',{'name':'Private','organization':'child'},x,201);assert call('customers',token=y)==[]
# Mixed scopes must not combine across permissions.
call('organizations',{'id':'other','name':'Other','parent':'root','active':True},x)
call('roles',{'id':'wide-read','permissions':['crm.customers.read'],'scope':'tenant'},x)
call('roles',{'id':'own-write','permissions':['crm.customers.create'],'scope':'own'},x)
call('users',{'id':'mixed','password':pw,'roles':['wide-read','own-write'],'organization':'child','active':True},x)
m=login(a,'mixed')
call('customers',{'name':'Own','organization':'child'},m,201)
call('customers',{'name':'Other','organization':'other'},m,403)
call('customers',{'name':'Unknown','organization':'missing'},m,403)
call('customers',{'name':'Unassigned','organization':''},m,403)
call('customers',{'name':'Sibling','organization':'other'},x,201)
assert {c['organization'] for c in call('customers',token=z)}=={'child'}
assert {c['organization'] for c in call('customers',token=m)}=={'child','other'}
assert [o['id'] for o in call('customer-organizations',token=m)]==['child']
call('roles',{'id':'own-write','permissions':['crm.customers.create'],'scope':'tenant'},x)
assert 'other' in [o['id'] for o in call('customer-organizations',token=m)]
call('roles',{'id':'own-write','permissions':['crm.customers.create'],'scope':'own'},x)
call('customers',{'name':'Revoked scope','organization':'other'},m,403)
call('roles',{'id':'branch','permissions':['crm.customers.read'],'scope':'subtree'},x)
call('users',{'id':'manager','password':pw,'roles':['branch'],'organization':'root','active':True},x)
assert len(call('customers',token=login(a,'manager')))==3
# Advanced grants: relationship read, deny precedence and temporal expiry.
import time
other=next(c for c in call('customers',token=x) if c['organization']=='other')
rel={'id':'rel','user':'tester','resource':other['id'],'kind':'assignee','active':True}
call('relationships',rel,x)
g={'id':'rel-grant','user':'tester','role':'read','scope':'relation','organization':'assignee','effect':'allow','starts':0,'ends':0}
call('grants',g,x)
assert other['id'] in {c['id'] for c in call('customers',token=z)}
call('grants',dict(g,id='deny',effect='deny'),x)
assert other['id'] not in {c['id'] for c in call('customers',token=z)}
call('grants',dict(g,id='deny',effect='deny',ends=int(time.time())-1),x)
assert other['id'] in {c['id'] for c in call('customers',token=z)}
call('relationships',dict(rel,active=False),x)
assert other['id'] not in {c['id'] for c in call('customers',token=z)}
call('grants',g,z,403)
call('relationships',dict(rel,user='admin'),y,422)
call('organizations',{'id':'root','name':'Root','parent':'','active':False},x)
assert call('customers',token=m)==[]
call('customers',{'name':'Inactive','organization':'child'},m,403)
call('tenants',token=x,expected=403)
call('tenants',{'id':a,'name':a,'create':False,'active':False},s);call('me',token=x,expected=401)
print('Smoke checks passed; test tenants remain in database.')
