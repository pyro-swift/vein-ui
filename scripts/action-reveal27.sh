#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: action-reveal27.sh <0.0.27 pin> (arm64 Mac)' >&2; exit 2; }
private=$(mktemp -d "${TMPDIR:-/tmp}/vein-action-reveal27.XXXXXX")
trap 'rm -rf "$private"' EXIT
export TMPDIR="$private"
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/mac" mac-field-focus-roles-input
cd "$out/mac"
cp -R "$repo/fixtures/action-reveal27" probe
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
"$blood" --db "$out/mac-db" test \
    'action_reveal27.Tab reveals an already admitted partially clipped action' \
    'action_reveal27.An already visible action does not scroll and a wholly hidden action stays unadmitted' \
    --engine native --show-output --timeout 60
