#!/usr/bin/env bash
# Run onscreen via run-mac-onscreen-gates.sh. Each profile gets its own process.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[[ $# == 1 && $(uname -sm) == 'Darwin arm64' ]] || exit 2
controls_only=${VEIN_COVER_CONTROLS_ONLY:-0}
if [[ $controls_only != 0 && $controls_only != 1 ]]; then
    echo "VEIN_COVER_CONTROLS_ONLY must be 0 or 1" >&2
    exit 2
fi
source "$repo/scripts/prepare-blood26-portable.sh" "$1"
fixture="$repo/fixtures/blood26-mac-cover"
mkdir "$out/stock"
git -C "$pin/source" archive "$source" pkg/{ui,abi,color,gpu,motion,verify} | tar -xf - -C "$out/stock"
"$repo/scripts/stage-blood26-mac-host.sh" "$out/ws" >"$out/mac-stage.txt"
cp -R "$out/ws" "$out/probe"
cd "$out/probe"
p="$repo/patches/blood-v0.0.26-mac-cover-probe"
shasum -a 256 -c "$p.before.sha256"
git apply "$p.patch"
shasum -a 256 -c "$p.after.sha256"
for profile in stock ws probe; do
    cd "$out/$profile"
    echo 'Workspace { members:["pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify","sample","observer"] }' >workspace.blood
    mkdir sample
    cp -R "$repo/host_mac/visibility" observer
    cp "$fixture/"*.blood "$fixture/driver.m" sample/
    if [[ $profile != stock ]]; then
        sed 's/ui.WindowHost, Driver/ui.WindowHost, ui.MacReceiptHost, Driver/' "$fixture/main.blood" >sample/main.blood
    fi
done
cp -R "$out/stock" "$out/stock-meter"
cp -R "$out/ws" "$out/receipt-meter"
cp -R "$out/probe" "$out/trial"
sed '/assert vein_mac_visibility.sample(host) is .None/i\
        assert ui.MacReceiptHost.defer_covered(host) == 0u64
' "$out/probe/sample/main.blood" > "$out/trial/sample/main.blood"
cd "$out/stock-meter"
python3 "$fixture/meter.py" stock
for profile in receipt-meter trial; do
    cd "$out/$profile"
    p="$repo/patches/blood-v0.0.26-mac-accepted-frame"
    if [[ $profile == receipt-meter ]]; then shasum -a 256 -c "$p.before.sha256"; fi
    git apply --check "$p.patch"
    git apply "$p.patch"
    if [[ $profile == receipt-meter ]]; then shasum -a 256 -c "$p.after.sha256"; fi
    python3 "$fixture/meter.py" receipts
done
(cd "$out" && shasum -a 256 -c "$repo/evidence/blood26-mac-cover/diagnostics.sha256")
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Wshadow -Werror -Wstrict-prototypes -fsyntax-only "$fixture/driver.m"

controls=(stock ws stock-meter receipt-meter)
profiles=("${controls[@]}" trial)
for profile in "${profiles[@]}"; do
    cd "$out/$profile"
    "$blood" --db "$vein_build_root/$profile-db" build cover.main -o "$out/$profile-probe"
done

# Verify the same windowless route and identity negatives with and without the probe.
for profile in ws probe; do
    cd "$out/$profile"
    cp "$repo/fixtures/blood26-mac-receipts/receipt_tests.blood" pkg/ui/app/
    "$blood" --db "$vein_build_root/$profile-db" test \
        'ui.app.Mac receipt exact identity rejects zero time, stale generation, dropped and injected records' \
        'ui.app.Mac ordinary receipt gate never transfers queued inputs across pending or retired authority' \
        --engine native --timeout 30 --show-output
done

# A later clean run cannot erase either failure.
if [[ $controls_only == 1 ]]; then
    echo "CONTROLS ONLY. Trial built but will not run. Verifying the original archived measurements."
    (cd "$repo" && shasum -a 256 -c evidence/blood26-mac-cover/stale.sha256) | sed 's/^/SHA-256 /'
    python3 "$fixture/check.py" "$repo"/evidence/blood26-mac-cover/*.log | sed 's/^/Original capture /'
    profiles=("${controls[@]}")
fi
python3 "$fixture/test_negatives.py"
echo "PRODUCTION REJECTED. Archived trials exposed a stale receipt and a stale first drawable (AX 10 after sample 11)."
for profile in "${profiles[@]}"; do
    for mode in idle periodic; do
        echo "Profile $profile $mode"
        VEIN_TRACE_ACCEPTED_FRAME=1 COVER_MODE="$mode" "$out/$profile-probe" 2>&1 | tee "$out/$profile-$mode.log"
        if [[ $profile == trial ]]; then
            python3 "$fixture/check.py" --research "$out/$profile-$mode.log"
        else
            python3 "$fixture/check.py" "$out/$profile-$mode.log"
        fi
    done
done
echo "Cover probe REJECTED for production. Fewer covered draws, stale data on exposure."
