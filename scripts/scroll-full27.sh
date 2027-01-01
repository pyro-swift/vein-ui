#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == "Darwin arm64" ]] || { echo 'usage: scroll-full27.sh <0.0.27 pin> (arm64 Mac)' >&2; exit 2; }
private=$(mktemp -d "${TMPDIR:-/tmp}/vein-scroll-full27.XXXXXX")
trap 'rm -rf "$private"' EXIT
export TMPDIR="$private"
source "$repo/scripts/prepare-blood27.sh" "$1"
profile=mac-orphan-portal-focus-multiple-lists-inline-anchor-hug-select-only-fields-full-reveal
blood27_workspace "$out/mac" "$profile"
cd "$out/mac"
# Reuse the existing direct fixture and its helpers, including the exact
# previously failing nested traversal. Do not weaken the historical gate.
cp -R "$repo/fixtures/scroll-focus27" probe
cp "$repo/fixtures/scroll-full27/full_tests.blood" probe/
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
"$blood" --db "$out/mac-db" test \
    'scroll_focus27.a displayed partially visible focus is revealed on its next accepted paint' \
    'scroll_focus27.focus request on a new field reveals it and user scrolling stays independent' \
    'scroll_focus27.partially clipped focus reveals nearest and outer scrolls in reduced motion' \
    'scroll_focus27.nested scroll ancestors reveal a traversed field without a second focus order' \
    'scroll_focus27.fully clipped appended field reveals before pointer admission and scroll stays independent' \
    'scroll_focus27.a new fully clipped deferred target reveals only after identity receipt and activates only on visible receipt' \
    'scroll_focus27.disabled covered non-scroll clipped and transformed targets obtain no hidden focus or scroll' \
    --engine native --show-output --timeout 60 2>&1 | tee "$out/direct.log"
grep -Fq 'listed=0 picked=7 executed=7 passed=7 failed=0 skipped=0 refused=0' "$out/direct.log"
