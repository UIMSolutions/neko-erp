#!/usr/bin/env bash
# Private fixture; do not copy private artifacts to any public workflow.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${FRAMEWORK_VERSION:=26.12.3}"
: "${FOUNDATION_VERSION:=0.2.0}"
: "${FRAMEWORK_SHA:=59b365b12605bd8ceabf7a5263a6b0ac0d18f6bd}"
: "${DC:=ldc2}"
export FRAMEWORK_VERSION FOUNDATION_VERSION FRAMEWORK_SHA
[[ "$FRAMEWORK_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]
[[ "$FOUNDATION_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]
[[ "$FRAMEWORK_SHA" =~ ^[0-9a-f]{40}$ ]]
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/source" "$work/dub-home"
export DUB_HOME="$work/dub-home"
curl -fsSL --retry 2 --max-time 60 https://code.dlang.org/api/packages/uim-framework/info > "$work/registry.json"
python3 - "$work/registry.json" <<'PY'
import os, json, sys
from pathlib import Path
versions = json.loads(Path(sys.argv[1]).read_text())["versions"]
release = [p for p in versions if p["version"] == os.environ["FRAMEWORK_VERSION"]]
assert len(release) == 1, "Exact Framework registry version not indexed"
assert release[0]["commitID"] == os.environ["FRAMEWORK_SHA"], "Framework registry commit mismatch"
PY
# Copy only the actual dependency-free domain modules under test.
for module in neko/pim/domain/model.d neko/crm/domain/customer.d neko/events/domain/model.d neko/inventory/model.d neko/sales/deliveries/model.d neko/purchase/receipts/model.d; do
    mkdir -p "$work/source/$(dirname "$module")"
    cp "source/$module" "$work/source/$module"
done
cp tests/uim_contract.d "$work/source/app.d"
cat > "$work/dub.sdl" <<EOF
name "neko-erp-uim-contract"
targetType "executable"
sourcePaths "source"
dependency "uim-framework:core" version="==$FRAMEWORK_VERSION"
dependency "uim-foundation" version="==$FOUNDATION_VERSION"
EOF
cd "$work"
dub describe --compiler="$DC" > resolved.json
python3 - <<'PY'
import json, os
from pathlib import Path
packages = json.loads(Path("resolved.json").read_text())["packages"]
for family, expected, required in (
    ("uim-framework", os.environ["FRAMEWORK_VERSION"], "uim-framework:core"),
    ("uim-foundation", os.environ["FOUNDATION_VERSION"], "uim-foundation:core"),
):
    matches = [p for p in packages if p["name"] == family or p["name"].startswith(family + ":")]
    names = {p["name"] for p in matches}
    assert required in names and len(names) == len(matches), (family, names)
    assert all(p["version"] in (expected, "v" + expected) for p in matches), family
    print(f"Verified {family} {expected}: {len(matches)} graph entries")
PY
dub run --compiler="$DC"
