#!/usr/bin/env bash
# Launch only via run-mac-onscreen-gates.sh.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/blood26-mac-hierarchy"
mkdir "$out/stock" "$out/active"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" --accepted-frame-trace >"$out/mac-stage.txt"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only "$fixture/repaint/observer.m"

for profile in stock receipts active; do
    echo "Profile $profile"
    case "$profile" in
        stock) cd "$out/stock"; metadata=stock ;;
        receipts) cd "$out/ws"; metadata=staged ;;
        active)
            cp -R "$out/ws/pkg" "$out/active/"
            cd "$out/active"
            "$repo/scripts/stage-blood26-mac-hierarchy.sh" "$PWD"
            "$repo/scripts/stage-blood26-mac-active.sh" "$PWD"
            metadata=outline ;;
    esac
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' > workspace.blood
    mkdir -p sample
    cp "$fixture/package.blood" "$fixture/repaint/observer.m" "$fixture/repaint/main.blood" sample/
    cp "$fixture/$metadata.blood" sample/metadata.blood
    if [[ $profile != stock ]]; then
        sed 's/ui.WindowHost, Observer/ui.WindowHost, ui.MacReceiptHost, Observer/g' "$fixture/repaint/main.blood" >sample/main.blood
    fi
    "$blood" --db "$out/$profile-db" build hierarchy.main -o "$out/$profile-probe"
    VEIN_TRACE_ACCEPTED_FRAME=1 "$out/$profile-probe" 2>&1 | tee "$out/$profile.log"
    # Join the public control stamp to this window's accepted Metal trace, never
    # to an encode, an offscreen frame, or the next frame's presentation time.
    awk -v profile="$profile" '
        function val(field, pair) { split(field, pair, "="); return pair[2] }
        BEGIN { traced = profile != "stock" }
        /^VEIN_FRAME backend=metal source=presentedTime / {
            identity = $4 " " $5 " " $6 " " $10
            if (!traced || (id && identity != id) || val($7)+0 <= rev || val($9)+0 <= time) exit 1
            id = identity; window = $4; rev = val($7)+0; time = val($9)+0
        }
        /^Trial / { trial = $2 " " $3 " " $4; phase = val($4) }
        /^AX / { focus = $2 }
        /^Focus / {
            if (traced && (window != $3 || rev != val($4)+0)) exit 1
            gen = $6
        }
        /^Post / {
            if (focus != (profile == "active" ? "focus=AXRow/41" : "focus=AXGroup/0")) exit 1
            if (traced && (rev != val($2)+0 || time > val($3)+0)) exit 1
            post = trial " " focus " " gen " " $2 " " $3 " " $4
            end_ns = val($4)+0; posts++
        }
        /^Poll / { poll = "poll_" $2 " " $3 " " $4 }
        /^Result / {
            if (traced && (phase == "query" || phase == "sorting") && time <= end_ns) exit 1
            print post, poll, $2
            results++
        }
        END { if (posts != 30 || results != 30) exit 1 }
    ' "$out/$profile.log" >"$out/$profile-summary.txt"
done
