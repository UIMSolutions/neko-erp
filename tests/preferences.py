import os
"""Disposable integration instance only."""
from http_retry import open_request
import json, os, urllib.request, urllib.error
base=os.environ['NEKO_TEST_BASE_URL'].rstrip('/')+'/api/v1/'
def call(path, body=None, token=None):
    h={'Content-Type':'application/json'}
    if token: h['Authorization']='Bearer '+token
    with open_request(urllib.request.Request(base+path,data=None if body is None else json.dumps(body).encode(),headers=h), retry_login=(path == "login")) as r: return json.load(r)
def expect(code,*args):
    try: call(*args)
    except urllib.error.HTTPError as e: assert e.code==code,e.code
    else: raise AssertionError('expected rejection')
expect(401,'preferences')
t=call('login',{'tenant':'system','user':'admin','password':os.environ['NEKO_ADMIN_PASSWORD']})['token']
try:
    original=call('preferences',token=t)
    assert any(x['page']=='inbox' for x in call('contributions',token=t))
    if original['enabled']:
        v={'language':'en','theme':'dark','polling':False}
        try:
            call('preferences',v,t)
            assert all(call('preferences',token=t)[k]==x for k,x in v.items())
            expect(422,'preferences',{**v,'language':'invalid'},t)
            assert not call('notifications?before=nonexistent',token=t)['items']
        finally: call('preferences',{k:original[k] for k in v},t)
    else: expect(409,'preferences',{'language':'en','theme':'dark','polling':False},t)
finally: call('logout',{},t)
print('preferences integration passed')
