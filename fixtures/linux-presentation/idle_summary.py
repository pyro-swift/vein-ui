"""Summarize matched idle trials after validating their native receipts."""
import argparse
import json
from pathlib import Path
from statistics import median

from run_fixture import IDLE_COMPARE, check_report


def summarize(report):
    if not __debug__:
        raise RuntimeError("receipt checks require Python assertions")
    check_report(report, cpu_packet=True, mapping_gauge=True, idle_compare=True)
    trials = [m for m in report["modes"] if m["mode"] in IDLE_COMPARE]
    frames = [f for trial in trials for f in trial["rows"]]
    if len({(f["width"], f["height"], f["clock_id"]) for f in frames}) != 1:
        raise ValueError("mixed backing dimensions or feedback clocks")
    if any(len(m["rows"]) != 3 or m["idle_reclaim"]["restored"] != 1 for m in trials):
        raise ValueError("comparison requires a fresh frame after every idle period")
    if any(f["raw_presented"] != 1 or not 0 < f["commit_ns"] <= f["presented_ns"] for f in frames):
        raise ValueError("missing exact compositor feedback")
    result = {}
    for mode in IDLE_COMPARE:
        group = [m for m in trials if m["mode"] == mode]
        idle = [m["idle_reclaim"] for m in group]
        summary = {key: median(row[key] for row in idle) for key in (
            "end_idle_bytes", "idle_cpu_ns", "idle_pump_calls", "wake_to_receipt_ns")}
        for metric in ("rss_kib", "private_kib"):
            for index, phase in enumerate(("active", "threshold", "idle", "wake", "close")):
                values = [m["process_memory"][index][metric] for m in group]
                summary[phase + "_" + metric] = None if None in values else median(values)
        result[mode] = summary
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    print(json.dumps(summarize(json.loads(args.report.read_text())), indent=2))
