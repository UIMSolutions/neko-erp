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
# Verify Foundation independently whenever an immutable registry revision is supplied.
if [[ -n "${FOUNDATION_SHA:-}" ]]; then
    [[ "$FOUNDATION_SHA" =~ ^[0-9a-f]{40}$ ]]
    export FOUNDATION_SHA
    ref="refs/tags/v$FOUNDATION_VERSION"
    refs=$(git ls-remote https://github.com/UIMSolutions/uim-foundation.git "$ref" "$ref^{}")
    actual=$(printf '%s\n' "$refs" | awk -v ref="$ref" '$2 == ref {raw=$1} $2 == ref "^{}" {peeled=$1} END {print (peeled ? peeled : raw)}')
    test "$actual" = "$FOUNDATION_SHA"
    curl -fsSL --retry 2 --max-time 60 https://code.dlang.org/api/packages/uim-foundation/info > "$work/registry.json"
    python3 - "$work/registry.json" <<'PY'
import os, json, sys
from pathlib import Path
versions = json.loads(Path(sys.argv[1]).read_text())["versions"]
release = [p for p in versions if p["version"] == os.environ["FOUNDATION_VERSION"]]
assert len(release) == 1 and release[0]["commitID"] == os.environ["FOUNDATION_SHA"]
PY
fi
if [[ -n "${FRAMEWORK_CANDIDATE_DIR:-}" ]]; then
    # Candidate mode is explicit; use only the immutable public checkout tree.
    : "${FOUNDATION_SHA:?Foundation candidate SHA is required}"
    export FRAMEWORK_CANDIDATE_DIR
    test "$(git -C "$FRAMEWORK_CANDIDATE_DIR" rev-parse HEAD)" = "$FRAMEWORK_SHA"
    mkdir "$work/framework"
    git -C "$FRAMEWORK_CANDIDATE_DIR" archive "$FRAMEWORK_SHA" | tar -xf - -C "$work/framework"
    python3 - "$work/framework/core/dub.sdl" <<'PY'
import os, sys
from pathlib import Path
p = Path(sys.argv[1])
s = p.read_text()
old = 'dependency "uim-foundation" version="==0.2.0"'
new = 'dependency "uim-foundation" version="==' + os.environ["FOUNDATION_VERSION"] + '"'
assert s.splitlines().count(old) == 1
p.write_text(s.replace(old, new))
PY
    FRAMEWORK_DEPENDENCY='dependency "uim-framework:core" path="./framework"'
else
curl -fsSL --retry 2 --max-time 60 https://code.dlang.org/api/packages/uim-framework/info > "$work/registry.json"
python3 - "$work/registry.json" <<'PY'
import os, json, sys
from pathlib import Path
versions = json.loads(Path(sys.argv[1]).read_text())["versions"]
release = [p for p in versions if p["version"] == os.environ["FRAMEWORK_VERSION"]]
assert len(release) == 1, "Exact Framework registry version not indexed"
assert release[0]["commitID"] == os.environ["FRAMEWORK_SHA"], "Framework registry commit mismatch"
PY
    FRAMEWORK_DEPENDENCY="dependency \"uim-framework:core\" version=\"==$FRAMEWORK_VERSION\""
fi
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
$FRAMEWORK_DEPENDENCY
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
    if family == "uim-framework" and os.environ.get("FRAMEWORK_CANDIDATE_DIR"):
        root = Path("framework").resolve()
        assert all(Path(p["path"]).resolve().is_relative_to(root) for p in matches)
        print(f"Verified Framework candidate {os.environ['FRAMEWORK_SHA']}: {len(matches)} graph entries")
    else:
        assert all(p["version"] in (expected, "v" + expected) for p in matches), family
        print(f"Verified {family} {expected}: {len(matches)} graph entries")
PY
dub run --compiler="$DC"
