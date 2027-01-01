"""Recompute native progress and check the reported idle counter arithmetic."""
import argparse
import gzip
import json
from pathlib import Path

from linux_cycle_soak import Transcript, histogram_p95, idle_measurement, pct


def replay(root):
    report = json.loads((root / "linux_gate_report.json").read_text())
    lanes = report["selected_lanes"]
    if not lanes or len(set(lanes)) != len(lanes) or len(report["lanes"]) != len(lanes):
        raise ValueError("incomplete or duplicate lane set")
    for lane in lanes:
        backend = {"wayland": "LinuxBackendKind.Wayland", "x11": "LinuxBackendKind.X11"}[lane]
        row, = [r for r in report["lanes"] if r["backend"] == backend]
        seconds = row["soak_seconds_requested"]
        if type(seconds) is not int or not 15 <= seconds <= 7200:
            raise ValueError("expected a 15 second or longer gate")
        t = Transcript(100, seconds, lane)
        log = root / f"{lane}.stdout.log"
        stream = log.open() if log.exists() else gzip.open(str(log) + ".gz", "rt")
        with stream:
            for line in stream:
                t.line(line.rstrip())
        t.finish()
        expected = {
            "adapter": t.summary["adapter"],
            "cold_p95_ns": pct(t.cold_ns, 95),
            "input_p95_ns": pct(t.input_ns, 95),
            "soak_frames": t.frames,
            "soak_native_ns": t.soak_elapsed_ns,
            "sync_dt_p95_ns": histogram_p95(t.sync_hist, t.frames, t.sync_max),
            "sync_dt_max_ns": t.sync_max,
            "max_progress_gap_ns": t.max_progress_gap_ns,
            "sync_total_ns": t.sync_total_ns,
            "local_interval_count": t.frames - 1,
            "local_interval_max_ns": t.present_max if t.frames > 1 else None,
            "local_interval_p95_ns": histogram_p95(
                t.present_hist, t.frames - 1, t.present_max
            ) if t.frames > 1 else None,
            "timestamp_source": "legacy_local_submission",
            "compositor_display_confirmed": False,
            **idle_measurement(0, row["idle_cpu_ticks"], row["ticks_per_second"], row["idle_wall_seconds"]),
        }
        for field in ("cycles", "cycles_ok", "alloc", "reclaim", "gpu_up", "gpu_rel"):
            expected[field] = int(t.summary[field])
        for key, actual in expected.items():
            if row[key] != actual:
                raise ValueError(f"{lane} mismatch for {key}")
        print(lane, t.frames, "frames, transcript and idle arithmetic match")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    replay(parser.parse_args().directory)
