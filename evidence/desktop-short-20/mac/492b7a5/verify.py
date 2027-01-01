"""Replay the original Mac gate and independently verify its benchmark rows."""
import gzip
import hashlib
import json
from pathlib import Path
import sys


def verify_samples(bench):
    def number(row, key):
        raw = row[key]
        if not raw.isascii() or not raw.isdecimal() or len(raw) > 20:
            raise ValueError(key)
        return int(raw)

    def match(row, key, expected):
        if number(row, key) != expected:
            raise ValueError(f"incorrect {key}")

    def stats(samples, summary, prefix=""):
        ordered = sorted(samples)
        if not ordered or ordered[0] <= 0:
            raise ValueError("missing or nonpositive timing")
        for pct in (50, 95, 99):
            match(summary, f"{prefix}p{pct}_ns", ordered[(len(ordered)*pct+99)//100-1])
        match(summary, prefix+"max_ns", ordered[-1])

    for name, count in (("cold", 10), ("input", 20)):
        rows, totals = bench[name+"_trials"], bench[name+"_summary"]
        if len(rows) != count:
            raise ValueError(name+" count")
        for i, row in enumerate(rows):
            match(row, "idx", i)
            match(row, "ok", 1)
        match(totals, "trials", count)
        match(totals, "passed", count)
        match(totals, "failed", 0)
        stats([number(row, "ns") for row in rows], totals)

    rows, totals = bench["pipe_samples"], bench["pipe_burst"]
    if len(rows) != 60:
        raise ValueError("pipeline count")
    for i, row in enumerate(rows):
        match(row, "frame", i)
        number(row, "late_ns")
    match(totals, "frames", 60)
    match(totals, "receipts", 61)
    match(totals, "intervals", 60)
    intervals = [number(row, "interval_ns") for row in rows]
    stats(intervals, totals, "dt_")
    stats([number(row, "step_ns") for row in rows], totals, "step_")
    match(totals, "jank_16_7ms", sum(dt > 16_700_000 for dt in intervals))
    match(totals, "jank_33_3ms", sum(dt > 33_333_333 for dt in intervals))


def main():
    root = Path(__file__).resolve().parent
    sys.path.insert(0, str(root.parents[3]/"fixtures/desktop-gate"))
    from full_soak import verify_resources
    from soak_runner import verify_soak_receipt

    short = (root/"short.json").read_bytes()
    verify_samples(json.loads(short)["phases"]["bench"])
    result = json.loads(gzip.decompress((root/"full.json.gz").read_bytes()))
    valid, elapsed = verify_soak_receipt(result, 7200)
    times = [m["observed_ns"] for m in result["soak_markers"]]
    span = times[-1] - times[0]
    if not (valid and verify_resources(result) and span >= 7200 * 10**9
            and result["passed"] is True and result["external_phase_ns"] == span
            and result["elapsed_ns"] == elapsed
            and result["binary_sha256"] == (root/"binary.sha256").read_text().split()[0]
            and result["short_sha256"] == hashlib.sha256(short).hexdigest()):
        raise ValueError("inconsistent Mac soak evidence")
    print(f"native_ns={elapsed} external_ns={span} max_gap_ns={max(b-a for a,b in zip(times,times[1:]))}")
    print(next(line for line in result["lines"] if line.startswith("SOAK_SUMMARY ")))


if __name__ == "__main__":
    main()
