import os
from http_retry import open_request
import json, os, urllib.request, urllib.error
base=os.environ['NEKO_TEST_BASE_URL'].rstrip('/')+'/api/v1/'
def call(path, body=None, token=None):
    headers={'Content-Type':'application/json'}
    if token: headers['Authorization']='Bearer '+token
    req=urllib.request.Request(base+path,data=None if body is None else json.dumps(body).encode(),headers=headers)
    with open_request(req, retry_login=(path == "login")) as r: return json.load(r)
for path in ('contributions','search?q=CRM'):
    try: call(path)
    except urllib.error.HTTPError as e: assert e.code==401
    else: raise AssertionError('unauthenticated access')
t=call('login',{'tenant':'system','user':'admin','password':os.environ['NEKO_ADMIN_PASSWORD']})['token']
try:
    rows=call('contributions',token=t)
    assert any(r['page']=='dashboard' and r['de'] and r['en'] for r in rows)
    assert any(r['page']=='help' for r in call('search?q=Hilfe&lang=de',token=t))
    mods=call('modules',token=t)
    if any(m['id']=='crm' and m['configurable'] for m in mods):
        previous=next(m['enabled'] for m in mods if m['id']=='crm')
        try:
            call('modules',{'id':'crm','enabled':False},t)
            assert not any(r['page'] in ('customers','relationships') for r in call('contributions',token=t))
            assert not any(r['page']=='customers' for r in call('search?q=&lang=en',token=t))
        finally: call('modules',{'id':'crm','enabled':previous},t)
finally: call('logout',{},t)
print('contributions integration passed')
