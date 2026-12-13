import os
"""HTTP integration tests against disposable installation, not production."""
from http_retry import open_request
import json, os, urllib.request, urllib.error, uuid
BASE=os.environ['NEKO_TEST_BASE_URL'].rstrip('/')+'/api/v1/'
pw=os.environ['NEKO_ADMIN_PASSWORD']
def call(path, body=None, token=None, expected=200):
    req=urllib.request.Request(BASE+path,data=None if body is None else json.dumps(body).encode(),headers={'Content-Type':'application/json',**({'Authorization':'Bearer '+token} if token else {})})
    try:
        with open_request(req, retry_login=(path == "login" and expected == 200)) as r: status,data=r.status,json.load(r)
    except urllib.error.HTTPError as e: status,data=e.code,json.load(e)
    assert status==expected,(path,status,data)
    return data
def login(t,u='admin'):return call('login',{'tenant':t,'user':u,'password':pw})['token']
s=login('system'); suffix=uuid.uuid4().hex[:8]; a='audit-a-'+suffix;b='audit-b-'+suffix
for tenant in (a,b):call('tenants',{'id':tenant,'name':tenant,'password':pw,'create':True},s)
x=login(a);y=login(b)
call('roles',{'id':'reader','permissions':['modules.read'],'scope':'tenant'},x)
call('users',{'id':'tester','password':pw,'roles':['reader'],'organization':'','active':True},x)
z=login(a,'tester');call('audit',token=z,expected=403)
call('audit',expected=401)
call('audit?limit=201',token=x,expected=400)
rows=call('audit?limit=100',token=x)
assert any(r['actor']=='tester' and r['outcome']=='403' for r in rows)
assert any(r['action']=='login.success' and r['actor']=='tester' for r in rows)
assert all(r['actor']!='tester' for r in call('audit',token=y))
assert all(pw not in json.dumps(r) and z not in json.dumps(r) for r in rows)
page=call('audit?limit=2',token=x); older=call('audit?limit=2&before='+str(page[-1]['sequence']),token=x)
assert older and all(r['sequence']<page[-1]['sequence'] for r in older)
print('audit HTTP tests passed')
