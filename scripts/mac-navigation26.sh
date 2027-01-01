#!/usr/bin/env bash
# Launch only via run-mac-onscreen-gates.sh.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/blood26-mac-navigation"
mkdir "$out/stock" "$out/probe"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" --accepted-frame-trace >"$out/mac-stage.txt"
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only -I"$repo/fixtures/blood26-mac-hierarchy" "$fixture/observer.m"
cp -R "$out/ws/pkg" "$out/probe/"
for profile in probe ws stock; do
    echo "Profile $profile"
    cd "$out/$profile"
    if [[ $profile == probe ]]; then
        p="$repo/patches/blood-v0.0.26-mac-navigation-probe"
        shasum -a 256 -c "$p.before.sha256"
        git apply --check "$p.patch"
        git apply "$p.patch"
        shasum -a 256 -c "$p.after.sha256"
    fi
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample"] }' >workspace.blood
    mkdir sample
    cp "$fixture/"*.blood "$fixture/observer.m" "$repo/fixtures/blood26-mac-hierarchy/keyboard.h" sample/
    if [[ $profile != stock ]]; then
        sed 's/ui.WindowHost, Observer/ui.WindowHost, ui.MacReceiptHost, Observer/g' "$fixture/main.blood" >sample/main.blood
    fi
    "$blood" --db "$vein_build_root/$profile-db" build navigation.main -o "$out/$profile-navigation"
    VEIN_TRACE_ACCEPTED_FRAME=1 "$out/$profile-navigation" 2>&1 | tee "$out/$profile.log"
    "$blood" --db "$vein_build_root/$profile-db" test sample/ --engine native --timeout 30 --show-output
done
python3 "$fixture/check.py" "$out"

# Reuse only the two windowless receipt controls from the Mac gate.
for profile in ws probe; do
    cd "$out/$profile"
    cp "$repo/fixtures/blood26-mac-receipts/receipt_tests.blood" pkg/ui/app/
    "$blood" --db "$vein_build_root/$profile-db" test \
        'ui.app.Mac receipt exact identity rejects zero time, stale generation, dropped and injected records' \
        'ui.app.Mac ordinary receipt gate never transfers queued inputs across pending or retired authority' \
        --engine native --timeout 30 --show-output
done

# The probe alone admits Down during a pending paint. Exercise that branch directly.
cd "$out/probe"
cp "$fixture/probe/navigation_tests.blood" pkg/ui/app/
"$blood" --db "$vein_build_root/probe-db" test pkg/ui/app/navigation_tests.blood --engine native --timeout 30 --show-output
