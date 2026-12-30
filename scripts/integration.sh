#!/usr/bin/env bash
set -euo pipefail
export NEKO_TEST_BASE_URL=http://127.0.0.1:8080
: "${NEKO_DISPOSABLE_TEST_DB:?Set to 1 only on disposable test environment}"
[[ "$NEKO_DISPOSABLE_TEST_DB" == 1 ]]
: "${NEKO_ADMIN_PASSWORD:?Set disposable test admin password}"
python3 - <<'PYPORT'
import socket
with socket.socket() as s:
    # Permit reuse of closed connections in TIME_WAIT, not an active listener.
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind(('127.0.0.1',8080))
PYPORT
work=$(mktemp -d)
pid=''
cleanup(){
  local status=$?
  if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  if [[ "$status" != 0 && -f "$work/server.log" ]]; then
    echo 'Integration server log (disposable environment):' >&2
    cat "$work/server.log" >&2
  fi
  rm -rf "$work"
  return "$status"
}
trap cleanup EXIT
export NEKO_FILES_ROOT="$work/files" NEKO_FILES_ALLOW_UNSCANNED=1
export NEKO_DB="$work/test.sqlite3" NEKO_BIND=127.0.0.1
# Never run against production: caller must supply a fresh disposable PG database if configured.
./neko-erp >"$work/server.log" 2>&1 & pid=$!
for i in $(seq 1 60); do
  if ! kill -0 "$pid" 2>/dev/null; then cat "$work/server.log"; exit 1; fi
  if curl -fsS http://127.0.0.1:8080/ready >/dev/null; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:8080/ready
timeout 180 python3 tests/security_http.py
timeout 180 python3 tests/contributions.py
timeout 180 python3 tests/notifications.py
timeout 180 python3 tests/preferences.py
timeout 60 python3 tests/erp_entry_links.py
timeout 180 python3 tests/smoke.py
timeout 180 python3 tests/partners.py
timeout 180 python3 tests/products.py
timeout 180 python3 tests/units.py
timeout 180 python3 tests/calculation.py
timeout 180 python3 tests/exchange.py
timeout 180 python3 tests/partner_details.py
timeout 180 python3 tests/marketing_http.py
timeout 180 python3 tests/fleet_http.py
timeout 180 python3 tests/education_http.py
timeout 180 python3 tests/consumption_http.py
timeout 180 python3 tests/partner_relations.py
timeout 180 python3 tests/partner_finance.py
timeout 180 python3 tests/audit.py

timeout 180 python3 tests/inventory_http.py

timeout 180 python3 tests/inventory_receipt_http.py

timeout 180 python3 tests/inventory_shipment_http.py
timeout 180 python3 tests/master_usage_http.py
timeout 180 python3 tests/files_http.py
