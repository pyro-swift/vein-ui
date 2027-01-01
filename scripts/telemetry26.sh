#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 ]] || { echo "usage: $0 <pin26>" >&2; exit 2; }
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
cd "$out/ws"
cp -R "$repo/engine" .
cp -R "$repo/fixtures/telemetry26" sample
echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","engine","sample"] }' >workspace.blood
shasum -a 256 engine/*.blood sample/* >"$out/sources.sha256"
"$blood" --db "$vein_build_root/db" test sample/inbox_tests.blood --engine native --show-output | tee "$out/tests.log"
grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/tests.log"
"$blood" --db "$vein_build_root/db" build vein_telemetry.main -o "$vein_build_root/bench"
python3 sample/compare.py "$vein_build_root/bench" | tee "$out/trials.tsv"
