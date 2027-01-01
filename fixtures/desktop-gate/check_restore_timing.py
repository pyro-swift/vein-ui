"""Audit paired restore timings separately from the unchanged latency budget."""
from pathlib import Path
from statistics import median
import sys


def verify(lines):
    expected = ["false", "true", "true", "false", "false", "true"]
    records = []
    pending = None
    restored = routed = False
    for line in lines:
        if not line.startswith(("REST_PHASE phase=restored ", "REST_TIMING ", "REST_ROUTES_OK ", "REST_TRIAL_OK ")):
            continue
        kind, *parts = line.split()
        fields = dict(part.split("=", 1) for part in parts)
        if len(fields) != len(parts):
            raise ValueError("duplicate timing field")
        if kind == "REST_TIMING":
            if pending or len(records) == len(expected) or fields["short_wait"] != expected[len(records)]:
                raise ValueError("missing trial or unexpected arm order")
            sections = ["resume", "earlier", "drain", "commit", "submit", "confirm"]
            times = [int(fields[name + "_ns"]) for name in sections]
            if min(times) < 0 or sum(times) != int(fields["total_ns"]) or sum(times) <= 0:
                raise ValueError("inconsistent elapsed time")
            if not 0 <= int(fields["retry_wait_ns"]) <= int(fields["earlier_ns"]):
                raise ValueError("retry wait outside prior attempts")
            pending = fields
        elif kind == "REST_PHASE":
            if (not pending or restored or fields.get("preserved") != "1"
                    or fields.get("restore_ns") != pending["total_ns"] or fields.get("idle_ms") != "0"):
                raise ValueError("unmatched restored state")
            restored = True
        elif kind == "REST_ROUTES_OK":
            if not restored or routed or fields != dict(hidden="closed", pending="closed", stale="refused",
                                                     fresh="committed", cursor="current"):
                raise ValueError("missing or incorrect input evidence")
            routed = True
        else:
            if not pending or not routed or fields["restore_ns"] != pending["total_ns"]:
                raise ValueError("unmatched restore summary")
            if fields["leaked"] != "0" or fields["warm_delta"] != "0":
                raise ValueError("unbalanced resource counters")
            records.append(pending)
            pending, restored, routed = None, False, False
    if len(records) != len(expected):
        raise ValueError("incomplete series")
    return records


if __name__ == "__main__":
    rows = verify(Path(sys.argv[1]).read_text().splitlines())
    for arm in ("false", "true"):
        times = [int(r["total_ns"]) for r in rows if r["short_wait"] == arm]
        print(f"short_wait={arm} median_ns={median(times)} max_ns={max(times)} within_100ms={max(times) <= 100_000_000}")
