#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ($# == 1 || ($# == 2 && $2 == --parent)) && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: action-reveal27.sh <0.0.27 pin> [--parent] (arm64 Mac)' >&2; exit 2; }
private=$(mktemp -d "${TMPDIR:-/tmp}/vein-action-reveal27.XXXXXX")
trap 'rm -rf "$private"' EXIT
export TMPDIR="$private"
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=mac-field-focus-roles-input-anchor-flow-action-reveal
[[ ${2:-} != --parent ]] || profile=mac-field-focus-roles-input-anchor-flow
blood27_workspace "$out/mac" "$profile"
cd "$out/mac"
cp -R "$repo/fixtures/action-reveal27" probe
cp -R "$repo/fixtures/scroll-focus27" retained
cp "$repo/fixtures/scroll-full27/full_tests.blood" retained/
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"probe\",\"retained\"] }" >workspace.blood
"$blood" --db "$out/mac-db" test \
    'action_reveal27.Tab reveals an already admitted partially clipped action' \
    'action_reveal27.An already visible action does not scroll and a wholly hidden action stays unadmitted' \
    'action_reveal27.Pointer focus remains stationary and dismissal cancels a new action reveal' \
    'scroll_focus27.a displayed partially visible focus is revealed on its next accepted paint' \
    'scroll_focus27.focus request on a new field reveals it and user scrolling stays independent' \
    'scroll_focus27.partially clipped focus reveals nearest and outer scrolls in reduced motion' \
    'scroll_focus27.nested scroll ancestors reveal a traversed field without a second focus order' \
    'scroll_focus27.fully clipped appended field reveals before pointer admission and scroll stays independent' \
    'scroll_focus27.a new fully clipped deferred target reveals only after identity receipt and activates only on visible receipt' \
    'scroll_focus27.disabled covered non-scroll clipped and transformed targets obtain no hidden focus or scroll' \
    --engine native --show-output --timeout 60
