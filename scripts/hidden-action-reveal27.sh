#!/usr/bin/env bash
# Exact predecessor red or opt-in native candidate.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ($# == 1 || ($# == 2 && ($2 == --parent || $2 == --nested || $2 == --composed))) && $(uname -sm) == "Darwin arm64" ]] || {
    echo 'usage: hidden-action-reveal27.sh <0.0.27 pin> [--parent|--nested|--composed] (arm64 Mac)' >&2;exit 2;
}
private=$(mktemp -d "${TMPDIR:-/tmp}/vein-hidden-action-reveal27.XXXXXX")
trap 'rm -rf "$private"' EXIT
export TMPDIR="$private"
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=mac-field-focus-roles-input-anchor-flow-action-reveal-groups
[[ ${2:-} == --parent ]] || profile="$profile-hidden-action-reveal"
[[ ${2:-} != --composed ]] || profile="$profile-preferred-fit-declared-text-ellipsis-direct-outside-composed-action-reveal"
blood27_workspace "$out/native" "$profile"
cd "$out/native"
cp -R "$repo/fixtures/hidden-action-reveal27" probe
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
tests=('hidden_action_reveal27.Keyboard reaches an initially clipped then wholly hidden append action')
if [[ ${2:-} == --nested ]]; then
    tests=(
        'hidden_action_reveal27.Wholly clipped ordinary action reveals both scroll ancestors before focus and exit'
        'hidden_action_reveal27.Nested impossible or disabled ordinary action cannot steal focus or scroll'
    )
elif [[ ${2:-} == --composed ]]; then
    tests=(
        'hidden_action_reveal27.Reverse traversal keeps ordinary composed action after scrolling'
        'hidden_action_reveal27.Composed rows with independent child or conflicting key ownership stay excluded'
        'hidden_action_reveal27.Composed press dropped or retired receipt never activates the hidden action'
        'hidden_action_reveal27.Composed press intervening wheel cancels still unaccepted hidden focus'
        'hidden_action_reveal27.Hidden composed press is not an initial or programmatic focus grant'
        'hidden_action_reveal27.Keyboard reaches an initially clipped then wholly hidden append action'
        'hidden_action_reveal27.Hidden press does not enter initial or wrapping traversal'
        'hidden_action_reveal27.Unavailable and explicitly focused hidden presses do not reveal'
        'hidden_action_reveal27.Intervening wheel and dropped or retired action receipts never activate the hidden target'
        'hidden_action_reveal27.Wheel after submission cancels a still unaccepted hidden press focus'
        'hidden_action_reveal27.Wholly clipped ordinary action reveals both scroll ancestors before focus and exit'
        'hidden_action_reveal27.Nested impossible or disabled ordinary action cannot steal focus or scroll'
    )
elif [[ ${2:-} != --parent ]]; then
    cp -R "$repo/fixtures/scroll-focus27" retained
    cp "$repo/fixtures/scroll-full27/full_tests.blood" retained/
    cp -R "$repo/fixtures/action-reveal27" partial
    members="$members,\"retained\",\"partial\""
    tests+=(
        'hidden_action_reveal27.Hidden press does not enter initial or wrapping traversal'
        'hidden_action_reveal27.Unavailable and explicitly focused hidden presses do not reveal'
        'hidden_action_reveal27.Intervening wheel and dropped or retired action receipts never activate the hidden target'
        'hidden_action_reveal27.Wheel after submission cancels a still unaccepted hidden press focus'
        'action_reveal27.Tab reveals an already admitted partially clipped action'
        'action_reveal27.Pointer focus remains stationary and dismissal cancels a new action reveal'
        'scroll_focus27.a displayed partially visible focus is revealed on its next accepted paint'
        'scroll_focus27.focus request on a new field reveals it and user scrolling stays independent'
        'scroll_focus27.partially clipped focus reveals nearest and outer scrolls in reduced motion'
        'scroll_focus27.nested scroll ancestors reveal a traversed field without a second focus order'
        'scroll_focus27.fully clipped appended field reveals before pointer admission and scroll stays independent'
        'scroll_focus27.a new fully clipped deferred target reveals only after identity receipt and activates only on visible receipt'
    )
fi
echo "Workspace {members:[$members,\"probe\"]}" >workspace.blood
"$blood" --db "$out/native-db" test "${tests[@]}" --engine native --show-output --timeout 60
