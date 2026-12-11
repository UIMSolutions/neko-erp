from pathlib import Path
import re
files=list(Path('source').rglob('*.d'))
for p in files:
    s=p.read_text()
    if p.name != 'requestjson.d':
        assert 'req.json' not in s, p
    if 'requestJson(req)' in s:
        assert 'import neko.platform.adapters.requestjson : requestJson;' in s, p
    assert not re.search(r'\(req\s*,\s*res\s*\)\s*\{',s), p
s=Path('source/neko/audit/adapters/http.d').read_text()
assert 'scope(exit) recordResult();' in s
assert 'void recordResult()' in s
print('HTTP adapter compatibility: explicit handler types, JSON boundary and audit guard passed (static)')
