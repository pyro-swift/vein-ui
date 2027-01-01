#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ( $# == 1 || $# == 2 ) && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: scroll-focus27.sh <0.0.27 pin> [--baseline|--require-full] (arm64 Mac)' >&2; exit 2; }
mode=${2:---partial}
case "$mode" in
    --baseline) profile=mac-field-focus ;;
    --partial|--require-full) profile=mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields-partial-reveal ;;
    *) exit 2 ;;
esac
# All generated toolchain, database and fixture stages belong to this invocation.
private=$(mktemp -d "${TMPDIR:-/tmp}/vein-scroll-focus27.XXXXXX")
trap 'rm -rf "$private"' EXIT
export TMPDIR="$private"
source "$repo/scripts/prepare-blood27.sh" "$1"
blood27_workspace "$out/mac" "$profile"
cd "$out/mac"
cp -R "$repo/fixtures/scroll-focus27" probe
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
(cd "$repo/fixtures/scroll-focus27" && shasum -a 256 *.blood) >"$out/fixture.sha256"
run_tests() {
    local log=$1
    shift
    "$blood" --db "$out/mac-db" test "$@" --engine native --show-output --timeout 60 2>&1 | tee "$out/$log"
}
echo "Private scroll focus stage (removed on exit): $out"
if [[ "$mode" == --baseline ]]; then
    run_tests baseline.log probe/direct_tests.blood
    exit
fi
# The supported scope is three ordinary focus transitions. Completely clipped
# traversal is not part of this gate, and the full runner exits nonzero.
run_tests partial.log \
    'scroll_focus27.a displayed partially visible focus is revealed on its next accepted paint' \
    'scroll_focus27.focus request on a new field reveals it and user scrolling stays independent' \
    'scroll_focus27.partially clipped focus reveals nearest and outer scrolls in reduced motion'
grep -Fq 'listed=0 picked=3 executed=3 passed=3 failed=0 skipped=0 refused=0' "$out/partial.log"
echo 'PARTIAL REVEAL: 3 qualified checks passed; full traversal is a separate gate (--require-full)'
if [[ "$mode" == --require-full ]]; then
    run_tests full-traversal.log \
        'scroll_focus27.a dropped newly mounted focus cannot scroll a different accepted owner' \
        'scroll_focus27.nested scroll ancestors reveal a traversed field without a second focus order'
fi
