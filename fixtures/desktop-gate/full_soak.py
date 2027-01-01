"""Continue an exact Mac short gate with one uninterrupted wall-clock phase."""
import hashlib
import json
from pathlib import Path
import sys

from soak_runner import (CEILINGS, READY_TIMEOUT_S, SOAK_MAX_GAP_S,
                         run_phase_with_probe, unique_kv, verify_soak_receipt)


def verify_resources(result):
    limit = CEILINGS["max_rss_mib"] * 1024 * 1024
    if not 0 < result["ru_maxrss_bytes"] <= limit:
        return False
    ticks = [line for line in result["lines"] if line.startswith("SOAK_TICK ")]
    try:
        for i, line in enumerate(ticks):
            fields = unique_kv(line)
            # One lease, replaced after every fifth batch of twenty frames.
            # The previous texture is reclaimed on the next presentation.
            expected = (i + 1) // 5
            if (not 0 < int(fields["rss_bytes"]) <= limit
                    or int(fields["active_leases"]) != 1
                    or int(fields["gpu_uploads"]) != expected + 1
                    or int(fields["gpu_reclaimed"]) != i // 5):
                return False
    except (KeyError, TypeError, ValueError):
        return False
    return bool(ticks)


def main(out, seconds):
    binary = out / "desktop_gate_native"
    digest = hashlib.sha256(binary.read_bytes()).hexdigest()
    short = (out / "short.json").read_bytes()
    verdict = json.loads(short)["verdict"]
    required = ("idle_cpu_pass", "live_cpu_pass", "cycles_100_pass", "rss_pass",
                "zero_leaks_pass", "cold_p95_pass", "input_p95_pass", "soak_receipt_pass")
    if (seconds < CEILINGS["full_soak_seconds"]
            or not all(verdict[k] is True for k in required)
            or not (verdict["sync_pingpong_60hz_target_pass"] or verdict["pipelined_60hz_target_pass"])
            or (out / "binary.sha256").read_text().split()[0] != digest):
        raise ValueError("Short gate or executable mismatch")
    result = run_phase_with_probe(
        str(binary), {"VEIN_GATE_MODE": "soak", "VEIN_GATE_SOAK_SECONDS": str(seconds)},
        ready_prefix="SOAK_READY", sample_footprint_after_s=5,
        timeout_s=seconds + READY_TIMEOUT_S + 10,
        progress_timeout_s=SOAK_MAX_GAP_S, stream_soak=True)
    valid, elapsed = verify_soak_receipt(result, seconds)
    markers = result["soak_markers"]
    span = markers[-1]["observed_ns"] - markers[0]["observed_ns"] if markers else 0
    passed = (valid and verify_resources(result) and span >= seconds * 10**9
              and hashlib.sha256(binary.read_bytes()).hexdigest() == digest
              and (out / "short.json").read_bytes() == short)
    result.update(passed=passed, elapsed_ns=elapsed, external_phase_ns=span,
                  binary_sha256=digest, short_sha256=hashlib.sha256(short).hexdigest())
    (out / "full.json").write_text(json.dumps(result, indent=2))
    print(f"FULL_SOAK passed={passed} native_ns={elapsed} external_ns={span}")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]).resolve(), int(sys.argv[2])))
