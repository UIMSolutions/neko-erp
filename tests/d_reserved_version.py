"""Regression guard for the reserved D identifier reported by RC4 CI.
Not a D parser; current source uses ordinary quoted literals/comments.
"""
import pathlib,re
root=pathlib.Path(__file__).resolve().parents[1]
tokens=re.compile(r'//[^\n]*|/\*.*?\*/|/\+.*?\+/|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|`[^`]*`|\b(?:version|scope)\b',re.S)
for path in root.rglob('*.d'):
    for match in tokens.finditer(path.read_text()):
        if match.group()=='scope' and re.match(r'\s*\(\s*(exit|success|failure)\s*\)', path.read_text()[match.end():]):
            continue
        if match.group() in ('version','scope'):
            # Genuine conditional compilation is allowed when followed by a condition or assignment.
            # The current project has no such directives; require explicit review if introduced.
            raise AssertionError(f'{path}: unreviewed reserved token at offset {match.start()}')
print('D reserved version/scope identifier regression passed')
