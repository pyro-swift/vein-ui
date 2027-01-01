#!/usr/bin/env bash
# Exercise explicit replacements through the headless native client and declarative field.
set -euo pipefail
fixture=$(cd "$(dirname "$0")" && pwd -P)
repo=$(cd "$fixture/../.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && ( $# == 1 || ( $# == 2 && $2 == --baseline ) ) ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin> [--baseline]" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
source "$repo/scripts/mac-field-patches27.sh"
for profile in mac mac-outline; do
    echo "Native replacements on $profile"
    blood27_workspace "$out/$profile" "$profile"
    cd "$out/$profile"
    if [[ ${2:-} != --baseline ]]; then git apply "$field_range_patch"; fi
    git apply "$fixture/client.patch"
    git apply "$fixture/range-client.patch"
    mkdir probe
    cp "$fixture/package.blood" probe/
    # Reuse the stock ordinary and explicit range controls, excluding the separate receipt lane.
    sed '/^priv fn Probe.redraw_with_commit/,$d' "$fixture/edit_tests.blood" >probe/edit_tests.blood
    cat "$fixture/range-tests.inc" >>probe/edit_tests.blood
    echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
    log="$out/$profile-range.log"
    result=0
    "$blood" --db "$vein_build_root/$profile-range-db" test probe/ --engine native --timeout 60 --show-output >"$log" 2>&1 || result=$?
    cat "$log"
    if [[ ${2:-} == --baseline ]]; then
        [[ $result == 1 ]]
        grep -Fq 'replace range 0..1 edits=1 query=oldr' "$log"
        grep -Fq 'executed=7 passed=1 failed=6 skipped=0 refused=0' "$log"
    else
        [[ $result == 0 ]]
        grep -Fq 'executed=7 passed=7 failed=0 skipped=0 refused=0' "$log"
    fi
done
