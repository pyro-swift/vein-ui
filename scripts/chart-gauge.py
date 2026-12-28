"""Validate the owned chart fixture and compare its observation cost."""
import hashlib
import json
from pathlib import Path
import resource
import statistics
import subprocess
import sys
import time

KINDS = ("model", "decl", "draft", "shown", "previous", "layout", "projected", "encoded", "decl_text", "encoded_text")


def records(stderr, enabled):
    phases, closed, trials = [], [], []
    routes = {"CHART_GAUGE": phases, "CHART_GAUGE_CLOSED": closed, "CHART_TRIAL": trials}
    for line in stderr.splitlines():
        tag, *tokens = line.split()
        if tag not in routes:
            raise ValueError("unexpected fixture output")
        row = {}
        for token in tokens:
            key, value = token.split("=", 1)
            if key in row or not value.isascii() or not value.isdecimal():
                raise ValueError("invalid numeric record")
            row[key] = int(value)
        routes[tag].append(row)
    if [p["phase"] for p in phases] != (list(range(4)) if enabled else []):
        raise ValueError("incomplete owner phases")
    if enabled:
        owner = phases[0]["owner"]
        if owner <= 0 or closed != [{"phase": 4, "owner": owner, "owner_live": 0, "byte_observation_known": 0}]:
            raise ValueError("missing owned close")
        for phase, row in enumerate(phases):
            if row["owner"] != owner or row["revision"] != 1 or row["visible"] != (phase != 2):
                raise ValueError("owner or phase mismatch")
            if row["stroke_count"] != 54 or row["stroke_payload"] != 3456 or row["stroke_reserved"] < 3456:
                raise ValueError("chart payload changed")
            if phase in (1, 2) and row["frames"] != phases[0]["frames"]:
                raise ValueError("unexpected idle/hidden frame")
            if row["decl_text_reserved"] > row["decl_reserved"] or row["encoded_text_reserved"] > row["encoded_reserved"]:
                raise ValueError("subset exceeds enclosing storage")
            for kind in KINDS:
                if row[kind + "_reserved"] < row[kind + "_used"]:
                    raise ValueError("capacity smaller than used payload")
    elif closed:
        raise ValueError("disabled observer emitted owner data")
    if len(trials) != 1 or trials[0]["enabled"] != enabled or trials[0]["cycles"] != 1000:
        raise ValueError("invalid trial")
    return {"phases": phases, "close": closed, **trials[0]}


def main():
    binary, out, commit, manifest = sys.argv[1:]
    out = Path(out)
    artifact = hashlib.sha256(Path(binary).read_bytes()).hexdigest()
    report = {"source_commit": commit, "source_manifest_sha256": hashlib.sha256(Path(manifest).read_bytes()).hexdigest(),
              "binary_sha256": artifact, "backend": "portable_encoded_frame", "logical_width_pt": 140,
              "logical_height_pt": 80, "nominal_scale": 1, "cadence_hz": None,
              "native_submission_bytes": None, "gpu_residency_bytes": None, "samples": []}
    for ix, on in enumerate((0, 1, 1, 0, 0, 1), 1):
        start = time.monotonic_ns()
        before = resource.getrusage(resource.RUSAGE_CHILDREN)
        try:
            p = subprocess.run([str(Path(binary).resolve()), str(on)], capture_output=True, text=True, timeout=60)
            after = resource.getrusage(resource.RUSAGE_CHILDREN)
            if p.returncode or p.stdout:
                raise ValueError("fixture failed")
            row = records(p.stderr, on)
            row["cpu_ns"] = round((after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime) * 1e9)
            row["observation_interval_ns"] = time.monotonic_ns() - start
            if hashlib.sha256(Path(binary).read_bytes()).hexdigest() != artifact:
                raise ValueError("artifact changed")
            report["samples"].append(row)
        except (ValueError, KeyError, subprocess.TimeoutExpired) as e:
            report["failure"] = {"trial": ix, "enabled": on, "reason": type(e).__name__}
            out.write_text(json.dumps(report, indent=2) + "\n")
            print("FAIL: fixture or observation invalid", file=sys.stderr)
            return 1
    off = [r for r in report["samples"] if not r["enabled"]]
    on = [r for r in report["samples"] if r["enabled"]]
    # The observer checks zero heap allocations around each snapshot directly.
    # The whole trial must also have matching heap counters in both modes.
    if len({(r["allocations"], r["cumulative_heap_bytes"]) for r in off + on}) != 1:
        report["status"] = "FAIL"
        report["failure"] = {"reason": "observer changed cumulative heap counters"}
        out.write_text(json.dumps(report, indent=2) + "\n")
        return 1
    report["same_cumulative_heap"] = True
    report["median_elapsed_ns_disabled"] = statistics.median(r["elapsed_ns"] for r in off)
    report["median_elapsed_ns_enabled"] = statistics.median(r["elapsed_ns"] for r in on)
    report["median_cpu_ns_disabled"] = statistics.median(r["cpu_ns"] for r in off)
    report["median_cpu_ns_enabled"] = statistics.median(r["cpu_ns"] for r in on)
    report["status"] = "PASS"
    out.write_text(json.dumps(report, indent=2) + "\n")
    print("CHART_OWNER_GAUGE_OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
