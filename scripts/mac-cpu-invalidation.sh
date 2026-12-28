#!/bin/bash
# Called by the serial onscreen gate. Build both variants from exact sources.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
pin=$(cd "$1" && pwd)
ws=$(mktemp -d /tmp/vein-invalidation.XXXXXX)
echo "Evidence directory: $ws"
archive="$pin/blood-0.0.25-macos-arm64.tar.gz"
[[ $(shasum -a 256 "$archive" | cut -d' ' -f1) == d480f13c805a11a829297fd5dcc9cb0cef71fbcbbacae87725dd3edaabdbe566 ]]
cd "$ws"
mkdir tool
tar xf "$archive" -C tool
git -C "$pin/source" archive 427981f4d5a53da52eaa1f70b75170bd23c2de46 pkg/{ui,abi,color,gpu,motion,verify} | tar xf -
for stage in shared-glyphs shared-icons ordinary-authority cpu-current-paint; do
    "$repo/scripts/stage-blood25-mac-$stage.sh" "$ws" >>stage.log
done
echo 'Workspace { members:["cpu_runner_probe","pkg/ui","pkg/ui/app","pkg/ui/authority","pkg/ui/doc","pkg/ui/handoff","pkg/ui/render_plan","pkg/ui/tokens","pkg/abi","pkg/color","pkg/gpu","pkg/motion","pkg/verify"] }' >workspace.blood
export BLOOD_NO_VERDICT_CACHE=1 BLOOD_UI_MAC_CPU_RASTER=1 BLOOD_UI_CPU_INTERACTIVE=1
cp -R "$repo/fixtures/mac-cpu-noop" cpu_runner_probe
shell=pkg/ui/mac/shell_mac.m
for variant in baseline candidate; do
    if [[ $variant == candidate ]]; then
        "$repo/scripts/stage-blood25-mac-cpu-noop.sh" "$ws" >>stage.log
    fi
    # Count attempted submissions and renders, including refusals.
    cp "$shell" shell.clean
    sed -i '' -e '/^uint64_t blood_ui_present_frame(/i\
uint64_t fixture_submits, fixture_draws;
' -e '/^uint64_t blood_ui_present_frame(/,/uint64_t status=ui_cpu_render/s/^        cpu_revoke(s);$/        fixture_submits++; cpu_revoke(s);/' \
        -e '/uint64_t status=ui_cpu_render/i\
        fixture_draws++;
' "$shell"
    [[ $(grep -c 'fixture_submits++' "$shell") == 1 ]]
    tool/blood --all-errors build cpu_runner_probe.main -o "$variant"
    mv shell.clean "$shell"
    "./$variant" 2>&1 | tee "$variant.txt"
done
grep -q '^phase=2 n=1000 submit_calls=1000 raster_calls=1000 alloc=1000 accepted=1000 paint=1000 install=1000 pixels_changed=false$' baseline.txt
grep -q '^phase=2 n=1000 submit_calls=0 raster_calls=0 alloc=0 accepted=0 paint=0 install=0 pixels_changed=false$' candidate.txt

# The uninstrumented path must still reject an unpainted replacement and
# stale queued input, then accept a new click and retire on resize/hide.
f="$repo/fixtures/blood25-mac-cpu-current-paint"
mv cpu_runner_probe measured
mkdir cpu_runner_probe
cp "$f"/{main.blood,package.blood,owned_input.m} cpu_runner_probe/
cp "$f/vein25_cpu_authority_tests.blood" pkg/ui/app/
tool/blood --all-errors test pkg/ui/app/vein25_cpu_authority_tests.blood --engine native
tool/blood --all-errors build cpu_runner_probe.main -o owned
./owned
