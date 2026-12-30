#!/usr/bin/env bash
# Launch only via run-mac-onscreen-gates.sh.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/blood26-mac-hierarchy"
stage="$repo/scripts/stage-blood26-mac-active.sh"
mkdir "$out/stock" "$out/plain"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
cp -R "$out/ws/pkg" "$out/plain/"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" --accepted-frame-trace >"$out/mac-stage.txt"
if "$stage" "$out/ws" >"$out/no-outline.log" 2>&1; then exit 1; fi
grep -Fq 'pkg/ui/a11y.blood: FAILED' "$out/no-outline.log"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only "$fixture/active/observer.m"

for profile in stock staged outline trace active direct; do
    echo "Profile $profile"
    sample="$fixture/active"
    metadata=outline
    expected=5
    steps=3
    case "$profile" in
        stock) cd "$out/stock"; metadata=stock ;;
        staged) cd "$out/ws"; metadata=staged ;;
        outline) "$repo/scripts/stage-blood26-mac-hierarchy.sh" "$PWD" ;;
        trace) "$stage" "$PWD"; steps=15; expected=0 ;;
        active)
            cd "$out/plain"
            "$repo/scripts/stage-blood26-mac-host.sh" "$PWD"
            "$repo/scripts/stage-blood26-mac-hierarchy.sh" "$PWD"
            "$stage" "$PWD"
            expected=0 ;;
        direct) sample="$fixture"; expected=0 ;;
    esac
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' >workspace.blood
    mkdir -p sample
    cp "$fixture/package.blood" "$sample/observer.m" sample/
    cp "$fixture/$metadata.blood" sample/metadata.blood
    if [[ $profile == stock ]]; then
        cp "$sample/main.blood" sample/
    else
        sed 's/ui.WindowHost, Observer/ui.WindowHost, ui.MacReceiptHost, Observer/g' "$sample/main.blood" >sample/main.blood
    fi
    "$blood" --db "$out/$profile-db" build hierarchy.main -o "$out/$profile-probe"
    if [[ $profile == active ]]; then
        "$blood" --db "$out/$profile-db" test pkg/ui/a11y_tests.blood | tee "$out/a11y-tests.log"
    fi
    status=0
    VEIN_TRACE_ACCEPTED_FRAME=1 "$out/$profile-probe" 2>&1 | tee "$out/$profile.log" || status=${PIPESTATUS[0]}
    echo "$profile exit=$status"
    [[ $status == "$expected" ]] || { echo "Unexpected $profile result. Reassess the active projection." >&2; exit 1; }
    case "$profile" in
        staged|outline|trace)
            awk -v steps="$steps" '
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
            END { if (step != steps) exit 1 }
            ' "$out/$profile.log" || exit 1 ;;
    esac
done
