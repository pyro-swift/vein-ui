#!/usr/bin/env bash
# Probe Mac receipt admission in a windowless Scene. No AppKit input or Metal drawable.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws"
cd "$out/ws"
echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
cp "$repo/fixtures/blood26-mac-receipts/field_route_tests.blood" pkg/ui/app/
"$blood" --db "$vein_build_root/test-db" test pkg/ui/app/field_route_tests.blood --engine native --timeout 30 --show-output | tee "$out/field-route.log"
grep -Eq '^ok .*executed=2 passed=2 failed=0 skipped=0 refused=0$' "$out/field-route.log"
