"""Validate the resolved DUB graph, not merely the manifest constraint."""
import json
import sys

packages = json.load(sys.stdin)['packages']
versions = [p['version'] for p in packages if p['name'] == 'vibe-d']
if versions != ['0.10.7']:
    raise SystemExit(f'Expected exactly vibe-d 0.10.7; resolved: {versions!r}')
print('Resolved vibe-d 0.10.7 verified')
