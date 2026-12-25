#!/usr/bin/env bash
# Portable regression suite; does not certify native D or PostgreSQL behavior.
set -euo pipefail
cd "$(dirname "$0")/.."
export PYTHONDONTWRITEBYTECODE=1
node --check web/app.js
for test in tests/sales_print.js tests/purchase_print.js tests/inventory_workspace.js tests/delivery_reservation_workspace.js tests/workspace_navigation.js tests/iam_object_workspace.js tests/iam_access_workspace.js tests/master_object_workspace.js tests/master_usage_workspace.js tests/attachments_workspace.js; do
  node "$test"
done
python3 tests/manifest.py
python3 tests/resolved_dependencies_test.py
python3 tests/ci_healthcheck.py
python3 tests/d_reserved_version.py
python3 tests/http_adapter_compat.py
python3 tests/compiler_rc9.py
python3 tests/http_retry_test.py
python3 tests/test_target_test.py
python3 tests/docker_dependencies.py
python3 tests/postgres_backup_client.py
python3 tests/backup_sqlite.py
for test in tests/*_sql.py; do
  python3 "$test"
done
for script in scripts/*.sh; do bash -n "$script"; done
python3 - <<'PY'
import ast, pathlib
for path in pathlib.Path('tests').glob('*.py'):
    ast.parse(path.read_text(), filename=str(path))
print('Python test syntax passed')
PY
printf 'Portable regression suite passed\n'
