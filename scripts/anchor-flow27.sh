#!/usr/bin/env bash
# Independent native qualification of the explicit anchored out-of-flow declaration.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ ($# == 1 || $# == 2) && $(uname -sm) == "Darwin arm64" ]] || {
    echo 'usage: anchor-flow27.sh <0.0.27 pin> [new evidence directory] (arm64 Mac)' >&2; exit 2;
}
pin=$(cd "$1" && pwd -P)
artifacts=
if [[ $# == 2 ]]; then
    artifacts="$(cd "$(dirname "$2")" && pwd -P)/$(basename "$2")"
    mkdir "$artifacts"
fi
scratch=$(mktemp -d "${TMPDIR:-/tmp}/vein-anchor-flow27.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export TMPDIR="$scratch"
source "$repo/scripts/prepare-blood27.sh" "$pin"
parent=mac-field-focus-roles-input
candidate="$parent-anchor-flow"
members=$(echo "$members" | sed 's|,"pkg/ui/app"||')
fixture="$repo/fixtures/anchor-flow27"

# Same declarations and strict assertions in both lanes. Only the new optional
# argument is omitted on the earlier API; keep the old strict negative result.
for lane in parent candidate; do
    selected=$parent
    [[ $lane == parent ]] || selected=$candidate
    blood27_workspace "$out/$lane" "$selected"
    (
        cd "$out/$lane"
        mkdir probe
        cp "$fixture/"{package,tests}.blood probe/
        if [[ $lane == candidate ]]; then
            cp "$fixture/opt_in_tests.blood" probe/
            argument=', opted'
        else
            argument=
        fi
        cat >probe/attach.blood <<BLOOD
namespace anchor_flow27
fn attach(mut v:ui.View<u64>, anchor:ui.Id, spec:ui.AnchorSpec, gate_only:bool, policy:Option<ui.OverlayPolicy>, opted:bool)->bool {
    v.place_anchor(anchor,spec,gate_only,policy$argument)
}
BLOOD
        echo "Workspace {members:[$members,\"probe\"]}" >workspace.blood
        tests=(probe/tests.blood)
        if [[ $lane == candidate ]]; then tests+=(probe/opt_in_tests.blood); fi
        rc=0
        "$blood" --db "$out/$lane-db" test "${tests[@]}" --engine native --show-output --timeout 60 2>&1 | tee "$out/$lane.log" || rc=$?
        if [[ $lane == parent ]]; then
            [[ $rc != 0 ]]
            grep -Fq 'executed=7 passed=3 failed=4 skipped=0 refused=0' "$out/$lane.log"
            grep -Fq 'Fixed Row owner=' "$out/$lane.log"
            grep -Fq 'Hug Row owner=' "$out/$lane.log"
            grep -Fq 'stable=false rows=true' "$out/$lane.log"
            grep -Fq 'Wrapped Row owner=' "$out/$lane.log"
        else
            [[ $rc == 0 ]]
            grep -Fq 'executed=9 passed=9 failed=0 skipped=0 refused=0' "$out/$lane.log"
        fi
    )
    if [[ -n $artifacts ]]; then
        cp "$out/$lane.log" "$artifacts/"
        for image in "$out/$lane"/grouped-*.png "$out/$lane"/centered-canvas.png; do
            if [[ -f $image ]]; then cp "$image" "$artifacts/$lane-$(basename "$image")"; fi
        done
    fi
done

# Only the affected layout and existing anchor contracts, not unrelated gates.
(
    cd "$out/candidate"
    cp -R "$repo/engine" engine
    cp -R "$repo/fixtures/anchored-overlays" retained_anchor
    cp -R "$repo/fixtures/constraint-flow" retained_flow
    cp -R "$repo/fixtures/inline-anchor-hug27" retained_inline
    printf '%s\n' 'namespace inline_anchor_hug' 'fn historical()->bool {false}' >retained_inline/expect.blood
    echo "Workspace {members:[$members,\"probe\",\"engine\",\"retained_anchor\",\"retained_flow\",\"retained_inline\"]}" >workspace.blood
    "$blood" --db "$out/candidate-db" test pkg/ui/slab_layout_tests.blood \
        retained_anchor/overlay_tests.blood retained_flow/flow_tests.blood retained_inline/tests.blood \
        --engine native --show-output --timeout 60 2>&1 | tee "$out/regression.log"
    grep -Fq 'executed=80 passed=80 failed=0 skipped=0 refused=0' "$out/regression.log"
)
if [[ -n $artifacts ]]; then
    cp "$out/"{pin.txt,pristine.log,regression.log} "$artifacts/"
fi
