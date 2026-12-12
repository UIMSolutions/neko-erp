#!/usr/bin/env bash
# Local development only; never removes volumes or resets passwords.
set -euo pipefail
cd "$(dirname "$0")/.."
engine=${NEKO_CONTAINER_ENGINE:-}
if [[ -z $engine ]]; then
  if command -v podman >/dev/null; then engine=podman; else engine=docker; fi
fi
case "$engine" in podman|docker) ;; *) echo 'Use NEKO_CONTAINER_ENGINE=podman or docker' >&2; exit 1;; esac
file=${1:-neko.env}
if [[ ! -f $file ]]; then
  echo "Copy .env.example to $file, set unique passwords and matching DSN first." >&2
  exit 1
fi
if grep -q 'REPLACE_.*PASSWORD' "$file"; then echo 'Replace example passwords first.' >&2; exit 1; fi
if [[ $engine == podman && $(uname -s) == Linux && -z ${DOCKER_HOST:-} && -n ${XDG_RUNTIME_DIR:-} ]]; then
  socket="$XDG_RUNTIME_DIR/podman/podman.sock"
  if [[ ! -S $socket ]]; then
    echo 'Start the rootless API: systemctl --user enable --now podman.socket' >&2; exit 1
  fi
  export DOCKER_HOST="unix://$socket"
fi
args=(--env-file "$file" -f compose.yaml -f compose.app.yaml)
"$engine" compose "${args[@]}" config --quiet
"$engine" compose "${args[@]}" up --build -d
"$engine" compose "${args[@]}" ps
