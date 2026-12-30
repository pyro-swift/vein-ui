#!/usr/bin/env bash
# Reproduce the field-delivery counterexamples offscreen. Never stage these probes for a consumer.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && ( $# == 1 || ( $# == 2 && $2 == --baseline ) ) ]] ||
    { echo "usage: $0 <Blood-0.0.27-pin> [--baseline]" >&2; exit 2; }
source "$repo/scripts/prepare-blood27.sh" "$1"
fixture="$repo/fixtures/blood27-mac-field-route"
python3 "$fixture/test_overlap.py"
status=0
for profile in stock mac mac-outline; do
    echo "Offscreen text profile $profile"
    if [[ $profile == stock ]]; then
        # Keep the verified source pristine for the staged profiles.
        mkdir "$out/control"
        cp -R "$out/stock/pkg" "$out/control/"
        cd "$out/control"
        count=6
    else
        blood27_workspace "$out/$profile" "$profile"
        cd "$out/$profile"
        count=15
    fi
    git apply "$fixture/client.patch"
    mkdir probe
    cp "$fixture/package.blood" probe/
    if [[ $profile == stock ]]; then
        sed 's/, ui.MacReceiptHost//g' "$fixture/edit_tests.blood" >probe/edit_tests.blood
    else
        git apply "$fixture/clock.patch"
        cat "$fixture/edit_tests.blood" "$fixture/receipt-tests.inc" >probe/edit_tests.blood
    fi
    echo "Workspace { members:[$members,\"probe\"] }" >workspace.blood
    log="$out/$profile.log"
    result=0
    "$blood" --db "$out/$profile-field-db" test probe/ --engine native --timeout 60 --show-output >"$log" 2>&1 || result=$?
    cat "$log"
    if [[ ${2:-} == --baseline ]]; then
        record=staged
        if [[ $profile == stock ]]; then record=stock; fi
        [[ $result == 1 ]] && diff -u "$repo/evidence/blood27-mac-field-route/$record.log" "$log" || status=1
    else
        [[ $result == 0 ]] && grep -Fq "executed=$count passed=$count failed=0 skipped=0 refused=0" "$log" || status=1
    fi
done
exit "$status"
