#!/usr/bin/env bash
# Launch only via run-mac-onscreen-gates.sh.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $(uname -sm) == 'Darwin arm64' && ( $# == 1 || ( $# == 2 && $2 == --blood27 ) ) ]] || exit 2
if [[ ${2:-} == --blood27 ]]; then
    source "$repo/scripts/prepare-blood27.sh" "$1"
    blood27_workspace "$out/ws" mac
else
    source "$repo/scripts/prepare-blood26-portable.sh" "$1"
    mkdir "$out/stock"
    git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
    "$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" >"$out/mac-stage.txt"
fi
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only \
    "$repo/host_mac/visibility/visibility.m" "$repo/fixtures/blood26-mac-visibility/observer.m" \
    "$repo/fixtures/blood26-mac-restore/driver.m"

for profile in stock-control receipts-control stock-armed receipts-armed \
               stock receipts stock-observed receipts-observed hierarchy-observed; do
    echo "Profile $profile"
    case "$profile" in
        stock*) cd "$out/stock" ;;
        receipts*) cd "$out/ws" ;;
        hierarchy*)
            cd "$out/ws"
            if [[ ${2:-} == --blood27 ]]; then
                python3 "$repo/scripts/stage-blood27.py" "$PWD" mac-hierarchy --from mac
            else
                "$repo/scripts/stage-blood26-mac-hierarchy.sh" "$PWD"
            fi ;;
    esac
    case "$profile" in
        *-control|*-armed) entry=restore; check=${profile#*-}; driver=driver.m ;;
        *) entry=visibility; check=stock; driver=observer.m
           if [[ $profile == *-observed ]]; then check=observed; fi ;;
    esac
    fixture="$repo/fixtures/blood26-mac-$entry"
    mkdir -p sample
    cp "$fixture/$driver" sample/
    hosts='ui.WindowHost'
    [[ $profile == stock* ]] || hosts+=', ui.MacReceiptHost'
    extras=''
    if [[ $check == observed || $check == armed ]]; then
        expected_status=0
        hosts+=', vein_mac_visibility.Host'
        extras=',"observer"'
        mkdir -p observer
        cp "$repo/host_mac/visibility/"* observer/
        sed 's/deps: \[/deps: [Dep { name: "vein_mac_visibility", allow_ffi: true }, /' "$fixture/package.blood" >sample/package.blood
    else
        expected_status=5
        cp "$fixture/package.blood" sample/
    fi
    sed "s/provide { ui.WindowHost, vein_mac_visibility.Host }/provide { $hosts }/" "$fixture/$check.blood" >sample/check.blood
    sed "s/ui.WindowHost, Driver/$hosts, Driver/g" "$fixture/main.blood" >sample/main.blood
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"'"$extras"'] }' >workspace.blood
    "$blood" --db "$out/$profile-db" build "$entry.main" -o "$out/$profile-probe"
    if [[ $check == armed ]]; then
        "$blood" --db "$out/$profile-db" test sample/check.blood --engine native --timeout 30 --show-output
    fi
    status=0
    VEIN_TRACE_RESTORE=1 "$out/$profile-probe" 2>&1 | tee "$out/$profile.log" || status=${PIPESTATUS[0]}
    echo "$profile exit=$status"
    [[ $status == "$expected_status" ]]
    case "$check" in
        stock) grep -Fxq 'Visibility unavailable from unchanged WindowInfo and handle' "$out/$profile.log" ;;
        control) grep -Fxq 'No Runner turn within 2s after non-key restore' "$out/$profile.log" ;;
        armed)
            # Two non-key restores must wake through the bridge. Minimize may also return via focus.
            awk '
                /^front covered / { started=1 }
                / first_return_us=/ { resumed++ }
                /^VEIN_RESTORE / && started {
                    if ($5 != "valid=0" || (retired < 2 && $4 != "posted=1") ||
                        (retired >= 3 && $4 != "posted=0") || (resumed > retired && $4 == "posted=1")) exit 1
                    retired++
                }
                /^Reused slot / { reused=1 }
                END { if (!reused || resumed != 3 || retired != 6) exit 1 }
            ' "$out/$profile.log" ;;
    esac
done
