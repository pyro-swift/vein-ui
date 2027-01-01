"""Validate numeric Mac owner observations from the private fixture."""
import json, pathlib, statistics, sys
lines = pathlib.Path(sys.argv[1]).read_text().splitlines()
rows, phases, flights = [], [], []
owned = sys.argv[3] == "--confirm-owned-window"
sequence = ["FLIGHTS", "NATIVE_GAUGE_HEADLESS"] * 6
if owned:
    sequence += ["NATIVE_GAUGE_CPU"] * 5
if [ln.partition(" ")[0] for ln in lines] != sequence + ["MAC_NATIVE_GAUGE_OK"]:
    raise SystemExit("FAIL: missing, extra or reordered owner records")
groups = {"FLIGHTS": flights, "NATIVE_GAUGE_CPU": phases, "NATIVE_GAUGE_HEADLESS": rows}
for ln in lines[:-1]:
    kind, *fields = ln.split()
    kv = {}
    for tok in fields:
        k, v = tok.split("=", 1)
        if k in kv or not v.isascii() or not v.isdecimal() or len(v) > 20:
            raise SystemExit("FAIL: invalid gauge field")
        kv[k] = int(v)
    groups[kind].append(kv)
if [r["trial"] for r in rows] != list(range(1,7)) or [r["enabled"] for r in rows] != [0,1,1,0,0,1]:
    raise SystemExit("FAIL: missing or reordered native pair")
if flights != [dict(trial=r["trial"], enabled=r["enabled"], submitted=12*r["enabled"],
                    completed=12*r["enabled"], peak=r["enabled"], remaining=0) for r in rows]:
    raise SystemExit("FAIL: unbalanced Metal submissions")
expected = list(range(5)) if owned else []
if [r["phase"] for r in phases] != expected:
    raise SystemExit("FAIL: incomplete owned-window lifecycle")
for i, r in enumerate(phases):
    active = i in (0, 1, 3)
    if (r["owner"] != 1 or r["handle_live"] != (i != 4)
            or r["acquired"] != (1 if i < 3 else 2)
            or r["retired"] != r["acquired"] - int(active)
            or (r["ctx_span"] > 0) != active or (r["image_span"] > 0) != active
            or (i and r["elapsed_ns"] <= phases[i-1]["elapsed_ns"])):
        raise SystemExit("FAIL: invalid native owner observation")
if any(r["elapsed_ns"] <= 0 or r["pending_slots"] != 0
       or r["gpu_resident_known"] or r["drawable_bytes_known"]
       or (r["width_px"], r["height_px"], r["scale_milli"]) != (1920, 1360, 2000)
       for r in rows):
    raise SystemExit("FAIL: invalid offscreen sample")
off = [r for r in rows if r["enabled"] == 0]
on = [r for r in rows if r["enabled"] == 1]
if len(off) != 3 or len(on) != 3 or any(r["close_witness"] != r["enabled"] for r in rows):
    raise SystemExit("FAIL: incomplete or unbalanced native Mac #140 trials")
med_off = statistics.median([r["elapsed_ns"] for r in off])
med_on = statistics.median([r["elapsed_ns"] for r in on])
cpu_off = statistics.median([r["cpu_us"] for r in off])
cpu_on = statistics.median([r["cpu_us"] for r in on])
overhead_ratio = (med_on / med_off) if med_off > 0 else 1.0
out_doc = {
    "status": "PASS",
    "scope": "native Mac headless sampled Metal owner slots; CPU phases only with --confirm-owned-window",
    "elapsed_median_ns_disabled": med_off,
    "elapsed_median_ns_enabled": med_on,
    "overhead_ratio": overhead_ratio,
    "cpu_median_us_disabled": cpu_off,
    "cpu_median_us_enabled": cpu_on,
    "samples": rows,
    "flights": flights,
    "owned_cpu_phases": phases,
}
pathlib.Path(sys.argv[2]).write_text(json.dumps(out_doc, indent=2, sort_keys=True) + "\n")
print(f"RESOURCE_GAUGES_MAC_NATIVE_OK overhead_ratio={overhead_ratio:.3f}")
