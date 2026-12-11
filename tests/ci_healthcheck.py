"""Regression for GitHub runner Docker service options quoting."""
from pathlib import Path
import re
import shlex

workflow = Path('.github/workflows/kernel.yml').read_text()
match = re.search(r'^        options: >-\n((?:          [^\n]+\n)+)', workflow, re.M)
assert match, 'Missing folded service options'
options = ' '.join(line.strip() for line in match[1].splitlines())
# Runner command parsing recognizes double quotes, not shell single quotes.
lexer = shlex.shlex(options, posix=True)
lexer.whitespace_split = True
lexer.quotes = '"'
lexer.commenters = ''
assert list(lexer) == ['--health-cmd', 'pg_isready -U neko -d neko', '--health-interval', '5s', '--health-timeout', '3s', '--health-retries', '10']
print('CI healthcheck: Docker options tokenization passed')
