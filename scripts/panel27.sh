#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: panel27.sh <0.0.27 pin> (arm64 Mac)' >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
status=0
blood27_workspace "$out/mac" mac
cd "$out/mac"
mkdir panel
cp "$repo/fixtures/panel27/"*.blood panel/
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"panel\"] }" >workspace.blood
"$blood" --db "$out/mac-db" test panel/direct_tests.blood --engine native --show-output --timeout 60 | tee "$out/direct.log" || status=1
echo "Panel evidence: $out"
blood27_workspace "$out/retained" portable
cd "$out/retained"
cp -R "$repo/engine" .
cp -R "$repo/fixtures/panel27/retained" retained
echo "Workspace { members:[$members,\"engine\",\"retained\"] }" >workspace.blood
"$blood" --db "$out/retained-db" test retained/contents_tests.blood --engine native --show-output --timeout 60 | tee "$out/retained.log" || status=1
exit "$status"
