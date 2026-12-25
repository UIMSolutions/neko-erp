#!/usr/bin/env bash
# Read-only checks against an existing local Compose deployment.
set -euo pipefail
cd "$(dirname "$0")/.."
engine=${NEKO_CONTAINER_ENGINE:-podman}
case "$engine" in podman|docker) ;; *) echo 'Invalid container engine' >&2; exit 1;; esac
file=${1:-neko.env}
[[ -f $file ]] || { echo 'Missing environment file' >&2; exit 1; }
args=(--env-file "$file" -f compose.yaml -f compose.app.yaml)
compose() { "$engine" compose "${args[@]}" "$@"; }
compose ps
compose exec -T app curl -fsS --max-time 5 http://127.0.0.1:8080/ready
printf '\nApplication readiness passed\n'
psql_local() { compose exec -T postgres psql -X -At -U neko -d neko -v ON_ERROR_STOP=1 "$@"; }
history=$(psql_local -c "SELECT count(*)=45 AND min(version)=1 AND max(version)=45 AND count(DISTINCT version)=45 FROM neko_schema_migrations")
[[ $history == t ]] || { echo 'Schema history does not match version 045' >&2; exit 1; }
echo 'Schema history 001–045 passed'
result=$(psql_local -c 'SET row_security=off' -f - < scripts/inventory-consistency.sql)
# psql prints SET as a command tag; use the last output line.
[[ ${result##*$'\n'} == 0 ]] || { echo "Inventory consistency failed: $result" >&2; exit 1; }
echo 'Inventory consistency passed'
echo 'Read-only local checks passed; business workflows and recovery still require separate tests.'
