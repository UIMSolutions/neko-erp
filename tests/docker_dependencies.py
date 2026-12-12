from pathlib import Path
import re
text = Path('Dockerfile').read_text()
build, runtime = re.split(r'^FROM ubuntu:24\.04\s*$', text, maxsplit=1, flags=re.M)
for stage, package in [(build, 'zlib1g-dev'), (runtime, 'zlib1g')]:
    install = re.search(r'apt-get install[^\n]*? &&', stage).group()
    assert package in install.split(), package
assert 'dub build --compiler=ldc2 --build=release' in build
print('Docker dependency declarations: zlib build and runtime passed')
