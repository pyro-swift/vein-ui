#!/usr/bin/env bash
# Verify the high-level package against its legacy and current direct UI profiles.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 2 ]] || { echo 'usage: choice-consumer27.sh <Blood-0.0.27 pin> <Blood-0.0.26 pin>' >&2; exit 2; }
pin27=$(cd "$1" && pwd -P)
pin26=$(cd "$2" && pwd -P)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-choice-consumer.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch"
# The existing .26 portable package remains a supported dependency.
(
    source "$repo/scripts/prepare-blood26-portable.sh" "$pin26"
    cd "$out/ws"
    cp -R "$repo/engine" engine
    cp -R "$repo/fixtures/composite-semantics" choices
    echo 'Workspace { members:["pkg/ui","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","engine","choices"] }' > workspace.blood
    "$blood" --db "$out/db" test choices/semantic_tests.blood --engine native | tee "$out/legacy.log"
    grep -Fq 'executed=6 passed=6 failed=0 skipped=0 refused=0' "$out/legacy.log"
    cd "$scratch"
    rm -rf "$out"
)
source "$repo/scripts/prepare-blood27.sh" "$pin27"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
for profile in portable web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit-select-only; do
    lane="$out/$profile"
    blood27_workspace "$lane" "$profile"
    cd "$lane"
    cp -R "$repo/engine" engine
    cp -R "$repo/fixtures/composite-semantics" choices
    if [[ $profile == portable ]]; then
        echo "Workspace { members:[$members,\"engine\",\"choices\"] }" > workspace.blood
        "$blood" --db "$lane/db" test choices/semantic_tests.blood --engine native | tee "$lane/tests.log"
        grep -Fq 'executed=6 passed=6 failed=0 skipped=0 refused=0' "$lane/tests.log"
    else
        cp -R "$repo/fixtures/choice-consumer27" consumer
        echo "Workspace { members:[$members,\"engine\",\"choices\",\"consumer\"] }" > workspace.blood
        "$blood" --db "$lane/db" test choices/semantic_tests.blood consumer/consumer_tests.blood --engine native | tee "$lane/tests.log"
        grep -Fq 'executed=7 passed=7 failed=0 skipped=0 refused=0' "$lane/tests.log"
    fi
    cd "$scratch"
    rm -rf "$lane"
done
