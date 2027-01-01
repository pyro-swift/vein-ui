#!/usr/bin/env bash
# Opt-in ordinary host dismissal, with retained and raw Scene controls.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || { echo "usage: $0 <Blood-0.0.27-pin> (arm64 Mac)" >&2; exit 2; }
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-direct-outside.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch" PYTHONDONTWRITEBYTECODE=1
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=mac-field-focus-roles-input-anchor-flow-action-reveal-groups-hidden-action-reveal-preferred-fit-declared-text-ellipsis-direct-outside
blood27_workspace "$out/native" "$profile"
cd "$out/native"
cp -R "$repo/engine" engine
cp -R "$repo/fixtures/direct-outside27" probe
printf 'Workspace {members:[%s,"engine","probe"]}\n' "$(echo "$members" | sed 's|,"pkg/ui/app"||')" >workspace.blood
"$blood" --db "$out/native-db" check probe/direct_tests.blood
"$blood" --db "$out/native-db" test probe/direct_tests.blood probe/retained_tests.blood --engine native --show-output --timeout 40
