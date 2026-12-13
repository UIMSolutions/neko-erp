#!/usr/bin/env bash
# Administrative, read-only usage report. No delete authorization is inferred.
set -euo pipefail
if [[ $# != 3 || ( "$1" != partner && "$1" != product ) || -z "$2" || -z "$3" ]]; then
  echo 'Usage: master-usage.sh partner|product TENANT OBJECT_ID' >&2
  exit 2
fi
: "${PGDATABASE:?Select the intended database explicitly}"
root=$(cd "$(dirname "$0")/.." && pwd)
psql -X -v ON_ERROR_STOP=1 -v "object_kind=$1" -v "tenant=$2" -v "object_id=$3" -f "$root/scripts/master-usage.sql"
