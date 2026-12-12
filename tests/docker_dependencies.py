from pathlib import Path
import re
text = Path('Dockerfile').read_text()
build, runtime = re.split(r'^FROM ubuntu:24\.04\s*$', text, maxsplit=1, flags=re.M)
for stage, package in [(build, 'zlib1g-dev'), (runtime, 'zlib1g')]:
    install = re.search(r'apt-get install[^\n]*? &&', stage).group()
    assert package in install.split(), package
assert 'dub build --compiler=ldc2 --build=release' in build
print('Docker dependency declarations: zlib build and runtime passed')

assert 'libphobos2-ldc-shared106' in runtime
assert 'ldd /app/neko-erp' in runtime and 'not found' in runtime
smoke = Path('scripts/container-smoke.sh').read_text()
assert smoke.index('docker logs') < smoke.index('docker rm -f')
assert '.State.Running' in smoke and 'trap cleanup EXIT' in smoke
assert 'bash scripts/container-smoke.sh neko-erp:ci' in Path('.github/workflows/kernel.yml').read_text()
print('Container runtime dependency and diagnostic wiring passed')
