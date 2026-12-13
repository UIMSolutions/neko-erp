import os
"""Run only on disposable test application; tests legacy/manual dispatcher path."""
from http_retry import open_request
import json, os, urllib.request, urllib.error, uuid
base=os.environ['NEKO_TEST_BASE_URL'].rstrip('/')+'/api/v1/'
def call(path, body=None, token=None):
    headers={'Content-Type':'application/json'}
    if token: headers['Authorization']='Bearer '+token
    req=urllib.request.Request(base+path,data=None if body is None else json.dumps(body).encode(),headers=headers)
    with open_request(req, retry_login=(path == "login")) as r: return json.load(r)
try: call('notifications')
except urllib.error.HTTPError as e: assert e.code==401
else: raise AssertionError('unauthenticated inbox')
t=call('login',{'tenant':'system','user':'admin','password':os.environ['NEKO_ADMIN_PASSWORD']})['token']
try:
    before=call('notifications',token=t)
    if before['enabled']:
        name='notice-test-'+uuid.uuid4().hex
        call('customers',{'name':name,'organization':''},t)
        for _ in range(50):
            if not call('events/dispatch',{},t)['processed']: break
        after=call('notifications',token=t)
        ids={x['id'] for x in before['items']}
        new=[x for x in after['items'] if x['id'] not in ids]
        assert new and all(x['template']=='customer_created' for x in new)
        call('notifications/read',{'ids':[x['id'] for x in new]},t)
        assert all(x['read'] for x in call('notifications',token=t)['items'] if x['id'] in {n['id'] for n in new})
        assert isinstance(call('events/failed',token=t),list)
    else: assert before['unread']==0 and not before['items']
finally: call('logout',{},t)
print('notification integration passed')
