#!/bin/bash
# Portable logical ledger on the qualified engine toolchain.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
if [[ $# != 1 ]]; then echo "usage: $0 <Blood-v0.0.26-directory>" >&2; exit 2; fi
source "$repo/scripts/prepare-blood26-portable.sh"
mkdir -p "$out/ws/fixtures"
cp -R "$repo/engine" "$out/ws/engine"
cp -R "$repo/fixtures/resource-gauges" "$out/ws/fixtures/resource-gauges"
cat > "$out/ws/workspace.blood" <<'WORKSPACE'
Workspace { members: ["pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/verify", "engine", "fixtures/resource-gauges"] }
WORKSPACE

# Only tracked sources, with an exact Git commit and independently verified manifest.
git -C "$repo" diff --quiet HEAD --
head=$(git -C "$repo" rev-parse HEAD)
(cd "$repo" && shasum -a 256 engine/*.blood fixtures/resource-gauges/*.blood fixtures/resource-gauges/*.{m,h} scripts/{resource-gauges.sh,resource-gauges.py,mac-resource-gauges.sh,run-mac-onscreen-gates.sh} scripts/stage-*.sh patches/*.patch) > "$out/sources.sha256"
(cd "$repo" && shasum -a 256 -c "$out/sources.sha256" >/dev/null)
cd "$out/ws"
"$blood" --db "$vein_build_root/db" test fixtures/resource-gauges/gauge_tests.blood | tee "$out/tests.txt"
"$blood" --db "$vein_build_root/db" build vein_resource_gauges.main -o "$out/resource_gauges" | tee "$out/build.txt"
# Alternate the order; all six attempts are preserved, even if one fails.
failed=0
for mode in 0 1 1 0 0 1; do
    i=${i:-0}; i=$((i+1))
    python3 -I "$repo/scripts/resource-gauges.py" "$out/resource_gauges" "$mode" "$head" "$out/sources.sha256" > "$out/trial-$i.json" || failed=1
done
python3 - "$out" <<'PYCODE' || failed=1
import json, pathlib, statistics, sys
out = pathlib.Path(sys.argv[1])
rows = [json.loads((out / f"trial-{i}.json").read_text()) for i in range(1,7)]
off = [r for r in rows if r["enabled"] == 0]
on = [r for r in rows if r["enabled"] == 1]
if len(off) != 3 or len(on) != 3 or any(r["status"] != "PASS" for r in rows):
    raise SystemExit("FAIL: incomplete or failing trial(s)")
if len({r["artifact_sha256"] for r in rows}) != 1 or len({r["heap_allocations"] for r in rows}) != 1 or len({r["cumulative_heap_bytes"] for r in rows}) != 1:
    raise SystemExit("FAIL: artifact mismatch or observer allocation regression")
# Verify repeated checkpoint output, not raw private stderr or real GPU receipt.
if any(r["checkpoints"] != on[0]["checkpoints"] for r in on):
    raise SystemExit("FAIL: non-deterministic gauge output")
summary = {
    "status": "PASS",
    "scope": "portable logical fixture only",
    "samples": rows,
    "elapsed_median_ns_disabled": statistics.median([r["elapsed_ns"] for r in off]),
    "elapsed_median_ns_enabled": statistics.median([r["elapsed_ns"] for r in on]),
    "process_cpu_median_ns_disabled": statistics.median([r["process_cpu_ns"] for r in off]),
    "process_cpu_median_ns_enabled": statistics.median([r["process_cpu_ns"] for r in on]),
    "no_additional_heap_allocations": True,
    "physical_gate": "NOT_RUN",
}
(out / "summary.json").write_text(json.dumps(summary, indent=2, sort_keys=True) + "\n")
print("RESOURCE_GAUGES_PORTABLE_OK")
PYCODE
(cd "$repo" && shasum -a 256 -c "$out/sources.sha256" >/dev/null)
exit "$failed"
