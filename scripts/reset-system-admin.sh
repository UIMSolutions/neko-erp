#!/usr/bin/env bash
# Offline maintenance for a single-instance local Compose installation.
set -euo pipefail
set +x
cd "$(dirname "$0")/.."
engine=${NEKO_CONTAINER_ENGINE:-}
if [[ -z $engine ]]; then
  if command -v podman >/dev/null; then engine=podman; else engine=docker; fi
fi
case "$engine" in podman|docker) ;; *) echo 'Invalid container engine' >&2; exit 1;; esac
file=${1:-neko.env}
[[ -f $file ]] || { echo 'Missing environment file' >&2; exit 1; }
args=(--env-file "$file" -f compose.yaml -f compose.app.yaml)
"$engine" compose "${args[@]}" config --quiet
printf 'Stop all other ERP instances using this database before continuing.\n' >&2
read -r -p 'Type RESET to confirm offline maintenance: ' confirm
[[ $confirm == RESET ]] || exit 1
read -r -s -p 'New system/admin password (12–256 bytes): ' password; echo >&2
read -r -s -p 'Repeat password: ' repeat; echo >&2
[[ $password == "$repeat" ]] || { echo 'Passwords differ' >&2; exit 1; }
export LC_ALL=C
[[ ${#password} -ge 12 && ${#password} -le 256 ]] || { echo 'Invalid password length' >&2; exit 1; }
unset repeat
"$engine" compose "${args[@]}" stop app
# No secret in command arguments, environment variables, or shell history.
if printf '%s\n' "$password" | "$engine" compose "${args[@]}" run --rm --no-deps -T app reset-system-admin; then
  unset password
  "$engine" compose "${args[@]}" up -d --no-deps app
else
  unset password
  echo 'Recovery failed; app remains stopped. Inspect error before restarting.' >&2
  exit 1
fi
