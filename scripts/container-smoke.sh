#!/usr/bin/env bash
set -euo pipefail
export NEKO_DISPOSABLE_TEST_DB=1
export NEKO_TEST_BASE_URL=http://127.0.0.1:8080
cd "$(dirname "$0")/.."
: "${NEKO_ADMIN_PASSWORD:?required disposable admin password}"
cid=$(docker run -d -p 127.0.0.1:8080:8080 -e NEKO_ADMIN_PASSWORD "${1:-neko-erp:ci}")
cleanup() {
  local rc=$?
  if (( rc != 0 )); then
    docker inspect --format 'status={{.State.Status}} exit={{.State.ExitCode}} oom={{.State.OOMKilled}} error={{.State.Error}}' "$cid" >&2 || true
    docker logs --tail 200 "$cid" >&2 || true
  fi
  docker rm -f "$cid" >/dev/null || true
  return "$rc"
}
trap cleanup EXIT
ready=0
for i in $(seq 1 60); do
  if [[ $(docker inspect --format '{{.State.Running}}' "$cid") != true ]]; then
    echo 'Container stopped before readiness' >&2
    exit 1
  fi
  if curl -fsS --max-time 3 http://127.0.0.1:8080/ready; then ready=1; break; fi
  sleep 1
done
[[ $ready == 1 ]]
python3 tests/security_http.py
test "$(docker exec "$cid" id -u)" = 10001
