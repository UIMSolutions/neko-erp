"""Regression tests for the exact production dependency graph gate."""
import json
import pathlib
import subprocess
import sys

root = pathlib.Path(__file__).resolve().parents[1]
gate = root / 'scripts/verify-resolved-dependencies.py'
baseline = [
    dict(name='vibe-d', version='0.10.7'),
    dict(name='uim-foundation:core', version='0.3.0'),
    dict(name='uim-foundation:strings', version='0.3.0'),
]

def check(packages, success):
    result = subprocess.run([sys.executable, str(gate)],
                            input=json.dumps(dict(packages=packages)),
                            text=True, capture_output=True)
    assert (result.returncode == 0) == success, result.stdout + result.stderr

check(baseline, True)
check(baseline[:2], False)
check(baseline + baseline[1:2], False)
check(baseline[:1] + [dict(name='uim-foundation:core', version='0.1.0')] + baseline[2:], False)
check(baseline + [dict(name='uim-framework:core', version='26.12.3')], False)
check(baseline + [dict(name='uim-framework:core', version='26.12.4')], False)
for stale in ('0.2.0', '0.3.0-rc.1'):
    check([dict(p, version=stale) if p['name'].startswith('uim-foundation:') else p
           for p in baseline], False)
check([dict(name='vibe-d', version='0.10.6')] + baseline[1:], False)
print('Resolved production dependency graph regression passed')
