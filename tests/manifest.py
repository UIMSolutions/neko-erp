import json, pathlib
root=pathlib.Path(__file__).resolve().parents[1]
dependencies = json.loads((root/'dub.json').read_text())['dependencies']
assert dependencies['vibe-d'] == '0.10.7'
assert dependencies['uim-foundation:core'] == '0.3.0'
assert not any(name.split(':')[0] == 'uim-framework' for name in dependencies)
versions = json.loads((root/'dub.selections.json').read_text())['versions']
assert versions['uim-foundation'] == '0.3.0'
assert versions['vibe-d'] == '0.10.7'
seen=set(); pages=set()
for m in json.loads((root/'web/modules.json').read_text()):
    assert m['id'] not in seen and set(m['dependencies'])<=seen
    seen.add(m['id'])
    for c in m['contributions']:
        assert c['page'] not in pages
        assert all(c[k] for k in ('de','en','helpDe','helpEn'))
        pages.add(c['page'])
assert {'core','iam','audit','crm','pim','sales','purchase','inventory','sustainability','education','fleet','files'}==seen
assert {'dashboard','customers','sustainability','education','fleet','help'}<=pages
print('manifest and exact dependency pin passed')
