#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == "Darwin arm64" ]] || { echo "usage: select-only27.sh <Blood-0.0.27 pin> (arm64 Mac)" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only
blood27_workspace "$out/mac" "$profile"
cd "$out/mac"
cp -R "$repo/fixtures/select-only27" probe
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
"$blood" --db "$out/mac-db" test probe/direct_tests.blood --engine native --show-output --timeout 60 | tee "$out/native.log"
grep -Fq 'executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/native.log"
echo "Select-only direct evidence: $out"
