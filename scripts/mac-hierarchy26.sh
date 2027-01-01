#!/usr/bin/env bash
# Launch only via run-mac-onscreen-gates.sh.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/blood26-mac-hierarchy"
mkdir "$out/stock" "$out/trace"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
cp -R "$out/ws/pkg" "$out/trace/"
stage="$repo/scripts/stage-blood26-mac-hierarchy.sh"
mkdir "$out/no-receipts"
cp -R "$out/ws/pkg" "$out/no-receipts/"
if "$stage" "$out/no-receipts" >"$out/no-receipts.log" 2>&1; then exit 1; fi
grep -Fq 'pkg/ui/app/package.blood: FAILED' "$out/no-receipts.log"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" | tee "$out/mac-stage.txt"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/trace" --accepted-frame-trace >"$out/trace-stage.txt"

for profile in stock staged outline trace; do
    echo "Profile $profile"
    metadata="$profile"
    case "$profile" in
        stock) cd "$out/stock" ;;
        staged|outline) cd "$out/ws" ;;
        trace) cd "$out/trace"; metadata=outline ;;
    esac
    if [[ $metadata == outline ]]; then
        "$stage" "$PWD"
        xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only pkg/ui/mac/a11y_mac.m "$fixture/observer.m"
    fi
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' >workspace.blood
    mkdir -p sample
    cp "$fixture/"{package.blood,observer.m} sample/
    cp "$fixture/$metadata.blood" sample/metadata.blood
    if [[ $profile == stock ]]; then
        cp "$fixture/main.blood" sample/
    else
        sed 's/ui.WindowHost, Observer/ui.WindowHost, ui.MacReceiptHost, Observer/g' "$fixture/main.blood" >sample/main.blood
    fi
    "$blood" --db "$vein_build_root/$profile-db" build hierarchy.main -o "$out/$profile-probe"
    status=0
    VEIN_TRACE_ACCEPTED_FRAME=1 "$out/$profile-probe" 2>&1 | tee "$out/$profile.log" || status=${PIPESTATUS[0]}
    echo "$profile exit=$status"
    if [[ $metadata == outline ]]; then
        [[ $status == 0 ]]
    elif [[ $status != 5 ]]; then
        echo "Flat baseline changed. Reassess the hierarchy patch before reuse." >&2
        exit 1
    fi
done
# Every observed AX transition must follow a new accepted drawable in the trace.
awk '
/^VEIN_FRAME backend=metal source=presentedTime / {
    split($7, rev, "="); split($9, time, "=")
    if (rev[2]+0 <= last || time[2]+0 <= ns) exit 1
    last = rev[2]+0; ns = time[2]+0; accepted = 1
}
/^AX step=/ {
    step++
    if (!accepted || $2 != "step=" step) exit 1
    accepted = 0
}
END { if (step != 7) exit 1 }
' "$out/trace.log"
