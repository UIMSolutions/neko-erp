"""Static maintenance report guardrails; native PostgreSQL test still required."""
from pathlib import Path
import subprocess
root = Path(__file__).resolve().parents[1]
sql = (root/'scripts/master-usage.sql').read_text()
assert 'REPEATABLE READ READ ONLY' in sql
assert 'SET LOCAL row_security = off' in sql
assert 'unnest(c.conkey,c.confkey) WITH ORDINALITY' in sql
assert 't.tenant=%L AND t.id=%L' in sql
assert "c.contype='f'" in sql and 'c.confrelid=to_regclass' in sql
assert "WHEN 'partner' THEN 'crm_customers' ELSE 'pim_products'" in sql
assert sql.rstrip().endswith('ROLLBACK;')
for args in ([], ['unknown','a','b'], ['product','','b']):
    result = subprocess.run(['bash',str(root/'scripts/master-usage.sh'),*args],capture_output=True)
    assert result.returncode == 2
print('Master usage report static guardrails passed')
