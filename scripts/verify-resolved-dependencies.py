"""Validate the resolved DUB graph, not merely the manifest constraint."""
import json
import sys

packages = json.load(sys.stdin)['packages']
versions = [p['version'] for p in packages if p['name'] == 'vibe-d']
if versions != ['0.10.7']:
    raise SystemExit(f'Expected exactly vibe-d 0.10.7; resolved: {versions!r}')
foundation = sorted((p['name'], p['version']) for p in packages
                    if p['name'].split(':')[0] == 'uim-foundation')
expected = [('uim-foundation:core', '0.2.0'), ('uim-foundation:strings', '0.2.0')]
if foundation != expected:
    raise SystemExit(f'Expected Foundation graph {expected!r}; resolved: {foundation!r}')
if any(p['name'].split(':')[0] == 'uim-framework' for p in packages):
    raise SystemExit('Framework must not be a production dependency in this increment')
print('Resolved vibe-d 0.10.7 and Foundation 0.2.0 verified')
