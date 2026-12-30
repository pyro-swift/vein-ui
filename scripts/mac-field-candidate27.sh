#!/usr/bin/env bash
# Combined offscreen field trial. Keep test hooks out of the native and upstream controls.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && $# == 1 ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin>" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
fixture="$repo/fixtures/blood27-mac-field-route"
candidate=("$fixture"/{unmark-accept,range,ordered,unmark-bind}.patch)
shasum -a 256 "${candidate[@]}" | tee "$out/candidate.sha256"

check_tests() {
    local log="$out/$profile-$1.log" total=$2
    shift 2
    "$blood" --db "$PWD-db" test "$@" --engine native --timeout 60 --show-output 2>&1 | tee "$log"
    grep -Fq "executed=$total passed=$total failed=0 skipped=0 refused=0" "$log"
}

for profile in mac mac-outline mac-kit; do
    blood27_workspace "$out/$profile" "$profile"
    cd "$out/$profile"
    for patch in "${candidate[@]}"; do git apply "$patch"; done
    "$fixture/build-client.sh" -DTEST_BOUND_IME -o "$out/$profile-client"
    "$out/$profile-client"

    # Only this copy enables the synthetic receipt clock and native client commands.
    mkdir "$out/$profile-probe"
    cp -R pkg "$out/$profile-probe/"
    cd "$out/$profile-probe"
    for patch in client clock range-client expiry-clock; do git apply "$fixture/$patch.patch"; done
    mkdir probe
    cp "$fixture/package.blood" probe/
    cat "$fixture/edit_tests.blood" "$fixture/receipt-tests.inc" >probe/edit_tests.blood
    git apply "$fixture/ordered-probe.patch"
    cat "$fixture"/{ordered-tests,range-tests,range-ordered,unmark-bind-tests,expiry-tests}.inc >>probe/edit_tests.blood
    echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
    check_tests runner 38 probe/

    cd "$out/$profile"
    for test in pkg/ui/field/*_tests.blood pkg/ui/mac_shell_tests.blood; do
        cmp "$out/stock/$test" "$test"
    done
    check_tests fields 86 pkg/ui/field/*_tests.blood
    check_tests shell 2 pkg/ui/mac_shell_tests.blood \
        -k "UiMetalView handles growable IME" -k "blood_ui_adopt validates live handles"
done
