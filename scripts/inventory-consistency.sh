#!/usr/bin/env bash
# Use an explicitly selected database and trusted migration owner credentials.
set -euo pipefail
: "${PGDATABASE:?Select database explicitly}"
root=$(cd "$(dirname "$0")/.." && pwd)
# Disable RLS filtering or fail rather than report a partial scan as healthy.
result=$(PGOPTIONS="${PGOPTIONS:-} -c row_security=off" psql -X -At -v ON_ERROR_STOP=1 -f "$root/scripts/inventory-consistency.sql")
if [[ "$result" != 0 ]]; then
  echo "Inventory consistency check failed: $result mismatches" >&2
  exit 1
fi
echo 'Inventory consistency check passed (all tenants)'
