import json, pathlib
root=pathlib.Path(__file__).resolve().parents[1]
assert json.loads((root/'dub.json').read_text())['dependencies']['vibe-d']=='0.10.7'
seen=set(); pages=set()
for m in json.loads((root/'web/modules.json').read_text()):
    assert m['id'] not in seen and set(m['dependencies'])<=seen
    seen.add(m['id'])
    for c in m['contributions']:
        assert c['page'] not in pages
        assert all(c[k] for k in ('de','en','helpDe','helpEn'))
        pages.add(c['page'])
assert {'core','iam','audit','crm','pim','sales','purchase','inventory','files'}==seen
assert {'dashboard','customers','help'}<=pages
print('manifest and exact dependency pin passed')
