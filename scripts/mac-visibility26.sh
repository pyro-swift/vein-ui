#!/usr/bin/env bash
# Launch only via run-mac-onscreen-gates.sh.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/blood26-mac-visibility"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" >"$out/mac-stage.txt"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only \
    "$repo/host_mac/visibility/visibility.m" "$fixture/observer.m"

for profile in stock receipts stock-observed receipts-observed hierarchy-observed; do
    echo "Profile $profile"
    case "$profile" in
        stock*) cd "$out/stock" ;;
        receipts*) cd "$out/ws" ;;
        hierarchy*) cd "$out/ws"; "$repo/scripts/stage-blood26-mac-hierarchy.sh" "$PWD" ;;
    esac
    mkdir -p sample
    cp "$fixture/observer.m" sample/
    hosts='ui.WindowHost'
    [[ $profile == stock* ]] || hosts+=', ui.MacReceiptHost'
    extras=''
    if [[ $profile == *-observed ]]; then
        expected_status=0
        hosts+=', vein_mac_visibility.Host'
        extras=',"observer"'
        mkdir -p observer
        cp "$repo/host_mac/visibility/"* observer/
        sed 's/deps: \[/deps: [Dep { name: "vein_mac_visibility", allow_ffi: true }, /' "$fixture/package.blood" >sample/package.blood
        cp "$fixture/observed.blood" sample/check.blood
    else
        expected_status=5
        cp "$fixture/package.blood" sample/
        cp "$fixture/stock.blood" sample/check.blood
    fi
    sed "s/ui.WindowHost, Driver/$hosts, Driver/g" "$fixture/main.blood" >sample/main.blood
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"'"$extras"'] }' >workspace.blood
    "$blood" --db "$out/$profile-db" build visibility.main -o "$out/$profile-probe"
    status=0
    "$out/$profile-probe" 2>&1 | tee "$out/$profile.log" || status=${PIPESTATUS[0]}
    echo "$profile exit=$status"
    [[ $status == "$expected_status" ]]
    if [[ $expected_status == 5 ]]; then
        grep -Fxq 'Visibility unavailable from unchanged WindowInfo and handle' "$out/$profile.log"
    fi
done
