#!/bin/bash
# A local, network-free replay gate against a release archive and its matching source checkout.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
if [[ $# != 1 ]]; then echo "usage: $0 <Blood-v0.0.26-directory>" >&2; exit 2; fi
check_stock_style=true
source "$repo/scripts/prepare-blood26-portable.sh"
mkdir "$out/ws/fixtures"
cp -R "$repo/fixtures/identity" "$repo/fixtures/constraint-flow" "$repo/fixtures/anchored-overlays" "$repo/fixtures/composite-semantics" "$repo/fixtures/responsive-grid" "$repo/fixtures/keyed-collection" "$repo/fixtures/environment" "$repo/fixtures/resource-gauges" "$out/ws/fixtures/"
cp -R "$repo/engine" "$out/ws/engine"
cat > "$out/ws/workspace.blood" <<'WORKSPACE'
Workspace { members: ["pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/verify", "engine", "fixtures/identity", "fixtures/constraint-flow", "fixtures/anchored-overlays", "fixtures/composite-semantics", "fixtures/responsive-grid", "fixtures/keyed-collection", "fixtures/environment", "fixtures/resource-gauges"] }
WORKSPACE
cd "$out/ws"
cat fixtures/anchored-overlays/focus26.inc >> fixtures/anchored-overlays/overlay_tests.blood
# Keep the exact stock checks in the pre-stage run. The same two suites
# now check the derivative's precise ABI budget, not the pristine size.
# No source or installed toolchain is changed by this test-only adjustment.
shasum -a 256 -c "$repo/patches/blood-v0.0.26-staged-style-tests.before.sha256"
git apply --check "$repo/patches/blood-v0.0.26-staged-style-tests.patch"
git apply "$repo/patches/blood-v0.0.26-staged-style-tests.patch"
shasum -a 256 -c "$repo/patches/blood-v0.0.26-staged-style-tests.after.sha256"
for file in fixtures/keyed-collection/collection_tests.blood fixtures/environment/environment_tests.blood fixtures/environment/presentation_authority_tests.blood fixtures/resource-gauges/gauge_tests.blood fixtures/composite-semantics/semantic_tests.blood fixtures/responsive-grid/responsive_tests.blood fixtures/anchored-overlays/overlay_tests.blood fixtures/constraint-flow/flow_tests.blood fixtures/identity/identity_tests.blood pkg/ui/kit/overlays_tests.blood pkg/ui/kit/tabs_tests.blood pkg/ui/slab_layout_tests.blood pkg/ui/slab/memo_layout_tests.blood pkg/ui/a11y_tests.blood pkg/ui/gpu_abi_tests.blood pkg/ui/phase0_contract_tests.blood pkg/ui/slab_tests.blood; do
    echo "TEST $file" | tee -a "$out/tests.txt"
    "$blood" --db "$vein_build_root/db" test "$file" | tee -a "$out/tests.txt"
done
cp fixtures/keyed-collection/collection_tests.blood "$out/collection-positive.blood"
for negative in fixtures/keyed-collection/negative/*.blood.txt; do
    name=$(basename "$negative" .blood.txt)
    case "$name" in
        *-clone) expected=not_copyable ;;
        *-copy) expected=invalid_copy ;;
        *-unclosed) expected=linear_not_consumed ;;
        *) echo "Unknown negative: $name" >&2; exit 1 ;;
    esac
    cp "$negative" fixtures/keyed-collection/collection_tests.blood
    result=0
    "$blood" --db "$vein_build_root/db" test fixtures/keyed-collection/collection_tests.blood > "$out/$name.txt" 2>&1 || result=$?
    cat "$out/$name.txt"
    printf 'exit=%s\n' "$result" | tee -a "$out/$name.txt"
    [[ "$result" == 2 ]]
    grep -q "rejected $expected:" "$out/$name.txt"
    grep -q 'picked=1 executed=0 passed=0 failed=0 skipped=0 refused=1' "$out/$name.txt"
done
cp "$out/collection-positive.blood" fixtures/keyed-collection/collection_tests.blood
"$blood" --db "$vein_build_root/db" build vein_keyed_collection.main -o "$out/collection-bench" | tee "$out/bench-build.txt"
python3 - "$out/collection-bench" <<'BENCH' | tee "$out/bench.txt"
import resource
import subprocess
import sys
p = subprocess.run([sys.argv[1]], capture_output=True, text=True)
print(p.stdout, end="")
print(p.stderr, end="")
rss = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
print(f"process_peak_rss_bytes={rss if sys.platform == 'darwin' else rss * 1024} exit={p.returncode}")
sys.exit(p.returncode)
BENCH
(cd "$repo" && shasum -a 256 engine/*.blood fixtures/environment/*.blood fixtures/keyed-collection/*.blood fixtures/keyed-collection/negative/*.blood.txt fixtures/composite-semantics/*.blood fixtures/responsive-grid/*.blood fixtures/anchored-overlays/*.{blood,inc} fixtures/constraint-flow/*.blood fixtures/identity/*.blood fixtures/resource-gauges/*.blood patches/blood-v0.0.26-{composite,layout-environment,portable,staged-style-tests}* scripts/{stage-blood26-portable,prepare-blood26-portable,keyed-collection}.sh) | tee "$out/sources.sha256"
(cd "$repo" && shasum -a 256 -c "$out/sources.sha256")
