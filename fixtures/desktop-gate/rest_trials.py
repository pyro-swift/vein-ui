#!/usr/bin/env python3
"""
Matched >=3-rep Mac #141 Rest & Residency Trial Runner (Metal + CPU).

Compares no-trim baseline (idle_ms=0) vs 2s (idle_ms=2000) vs 10s (idle_ms=10000)
visible-idle thresholds (Metal only, CPU repeats the no-trim control) across identical wall-clock dwell windows, sampling:
  - proc_pid_rusage(RUSAGE_INFO_V4): rss_bytes, phys_footprint_bytes, CPU time
  - footprint: gpu_uma_dirty_bytes, gpu_uma_clean_bytes, gpu_uma_reclaimable_bytes
  - restore-to-#27 / restore-to-paint latency (ns)

Adopts a visible-idle threshold ONLY on measured footprint/UMA gain without #20
regressions; otherwise retains default (.None) and records measured NO-GO.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import selectors
import signal
import statistics
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parent))
from soak_runner import parse_kv, read_proc_rusage, sample_footprint

ARMS = [
    ("baseline", 0),
    ("idle_2s", 2000),
    ("idle_10s", 10000),
]


def run_single_trial(
    exe: str,
    lane: str,
    arm_name: str,
    idle_ms: int,
    dwell_ms: int,
    hidden_ms: int,
    timeout_s: float = 45.0,
) -> dict[str, Any]:
    env = os.environ.copy()
    env.update({
        "VEIN_GATE_MODE": "rest_trial",
        "VEIN_REST_IDLE_MS": str(idle_ms),
        "VEIN_REST_DWELL_MS": str(dwell_ms),
        "VEIN_REST_HIDDEN_MS": str(hidden_ms),
    })
    t0 = time.monotonic_ns()
    proc = subprocess.Popen(
        [exe],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        bufsize=0,
        env=env,
        start_new_session=True,
    )
    assert proc.stdout is not None and proc.stderr is not None
    sel = selectors.DefaultSelector()
    for pipe, name in ((proc.stdout, "stdout"), (proc.stderr, "stderr")):
        os.set_blocking(pipe.fileno(), False)
        sel.register(pipe, selectors.EVENT_READ, name)

    lines: list[str] = []
    stderr_chunks: list[bytes] = []
    buf = bytearray()
    phases: dict[str, dict[str, Any]] = {}
    summary: dict[str, str] = {}
    ri_start: dict[str, int] | None = None
    ri_end: dict[str, int] | None = None
    start_ns = end_ns = 0
    deadline = time.monotonic() + timeout_s
    timed_out = False

    def handle_line(raw: bytes) -> None:
        nonlocal ri_start, ri_end, start_ns, end_ns
        ln = raw.decode("utf-8", errors="replace").rstrip("\r")
        lines.append(ln)
        if ln.startswith("REST_PHASE "):
            kv = parse_kv(ln)
            phase = kv.get("phase", "unknown")
            ri = read_proc_rusage(proc.pid)
            sample_ns = time.monotonic_ns()
            fp = sample_footprint(proc.pid, timeout_s=1.0)
            if phase == "active" and ri is not None:
                ri_start = ri
                start_ns = sample_ns
            if phase == "restored" and ri is not None:
                ri_end = ri
                end_ns = sample_ns
            phases[phase] = {
                "line": kv,
                "rusage": ri,
                "footprint": fp,
            }
        elif ln.startswith("REST_TRIAL_OK "):
            summary.update(parse_kv(ln))

    try:
        while sel.get_map():
            if time.monotonic() > deadline:
                timed_out = True
                try:
                    os.killpg(proc.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                break
            events = sel.select(timeout=0.05)
            for key, _ in events:
                try:
                    data = os.read(key.fd, 65536)
                except BlockingIOError:
                    continue
                if not data:
                    sel.unregister(key.fileobj)
                    if key.data == "stdout" and buf:
                        handle_line(bytes(buf))
                        buf.clear()
                    key.fileobj.close()
                    continue
                if key.data == "stderr":
                    stderr_chunks.append(data)
                else:
                    parts = data.split(b"\n")
                    buf.extend(parts[0])
                    if len(parts) > 1:
                        handle_line(bytes(buf))
                        buf[:] = parts[-1]
                        for mid in parts[1:-1]:
                            handle_line(mid)
    finally:
        sel.close()

    rc = proc.wait(timeout=5)
    wall_ns = time.monotonic_ns() - t0
    cpu_pct = None
    if ri_start and ri_end and end_ns > start_ns:
        du = ri_end["user_ns"] - ri_start["user_ns"]
        ds = ri_end["sys_ns"] - ri_start["sys_ns"]
        cpu_pct = ((du + ds) / float(end_ns - start_ns)) * 100.0

    ok = (
        not timed_out
        and rc == 0
        and int(summary.get("restore_ns", "0")) > 0
        and all(p in phases for p in ("active", "visible_idle", "hidden", "restored"))
    )
    return {
        "lane": lane,
        "arm": arm_name,
        "idle_ms": idle_ms,
        "dwell_ms": dwell_ms,
        "hidden_ms": hidden_ms,
        "ok": ok,
        "exit_code": rc,
        "timed_out": timed_out,
        "wall_ns": wall_ns,
        "cpu_pct": cpu_pct,  # Total process CPU, active through restored.
        "cpu_interval_ns": end_ns - start_ns if cpu_pct is not None else None,
        "driver_cpu_pct": None,
        "restore_ns": int(summary["restore_ns"]) if "restore_ns" in summary else None,
        "phases": phases,
        "tail_lines": lines[-10:],
        "stderr": b"".join(stderr_chunks).decode("utf-8", errors="replace"),
    }


def extract_metric(trial: dict[str, Any], phase: str, domain: str, key: str) -> int | None:
    p = trial["phases"].get(phase)
    if not p:
        return None
    d = p.get(domain)
    if not d:
        return None
    return d.get(key)


def backing_measurement(trial: dict[str, Any], phase: str, lane: str) -> int | None:
    line = trial["phases"][phase]["line"]
    if lane == "cpu":
        # CGContext and CGImage can share storage.
        sizes = [int(line[k]) for k in ("cpu_ctx_bytes", "cpu_img_bytes") if k in line]
        return max(sizes, default=None)
    return int(line["transient_active"]) if "transient_active" in line else None


def observed_idle_trim(trial: dict[str, Any]) -> bool:
    idle = trial["phases"]["visible_idle"]["line"]
    active = backing_measurement(trial, "active", "metal")
    remaining = backing_measurement(trial, "visible_idle", "metal")
    return (int(idle.get("visible_idle_trims", 0)) > 0
            and active is not None and remaining is not None and remaining < active)


def summarize_lane(lane: str, trials: list[dict[str, Any]]) -> dict[str, Any]:
    by_arm: dict[str, dict[str, Any]] = {}
    raw_idle_fps: dict[str, list[int]] = {}
    for arm_name, _ in ARMS:
        rows = [t for t in trials if t["arm"] == arm_name]
        if not rows or any(not r["ok"] for r in rows):
            by_arm[arm_name] = {"ok": False, "reps": len(rows)}
            continue
        arm_sum: dict[str, Any] = {
            "ok": True,
            "reps": len(rows),
            "restore_ns_median": statistics.median([r["restore_ns"] for r in rows if r["restore_ns"] is not None]),
            "restore_ns_max": max(r["restore_ns"] for r in rows if r["restore_ns"] is not None),
            "cpu_pct_median": statistics.median([r["cpu_pct"] for r in rows if r["cpu_pct"] is not None]) if any(r["cpu_pct"] is not None for r in rows) else None,
            "phases": {},
        }
        for phase in ("active", "visible_idle", "hidden", "restored"):
            fps = [v for r in rows if (v := extract_metric(r, phase, "rusage", "phys_footprint_bytes")) is not None]
            rss = [v for r in rows if (v := extract_metric(r, phase, "rusage", "resident_bytes")) is not None]
            uma = [v for r in rows if (v := extract_metric(r, phase, "footprint", "uma_gpu_dirty_bytes")) is not None]
            backed = [v for r in rows if (v := backing_measurement(r, phase, lane)) is not None]
            metric = "cpu_backing_lower_bound_bytes_median" if lane == "cpu" else "transient_lease_count_median"
            if phase == "visible_idle":
                raw_idle_fps[arm_name] = fps
            arm_sum["phases"][phase] = {
                "phys_footprint_median": statistics.median(fps) if fps else None,
                "rss_median": statistics.median(rss) if rss else None,
                "gpu_uma_dirty_median": statistics.median(uma) if uma else None,
                metric: statistics.median(backed) if backed else None,
            }
        # Record visible-idle trim activity explicitly so OS VM noise cannot spoof a trim gain.
        arm_sum["visible_idle_trimmed_reps"] = sum(
            1 for r in rows
            if lane == "metal" and observed_idle_trim(r)
        )
        by_arm[arm_name] = arm_sum

    # Evaluate visible-idle adoption rule against baseline:
    # Require actual owned backing trim activity, >= 5% AND >= 1 MiB visible_idle phys_footprint
    # reduction across all matched reps (not VM page-compression variance), and restore_ns <= 100 ms.
    decision = "NO_GO_RETAIN_DEFAULT"
    reason = "No visible-idle threshold achieved backed reduction + >=5%/1MiB footprint gain without #20 regression."
    base = by_arm.get("baseline", {})
    base_fps = raw_idle_fps.get("baseline", [])
    if lane == "cpu":
        reason = "CPU trials repeat the no-trim control. No visible-idle policy was exercised."
    elif base.get("ok") and len(base_fps) == base["reps"]:
        base_fp = base["phases"]["visible_idle"]["phys_footprint_median"]
        for cand_name in ("idle_2s", "idle_10s"):
            cand = by_arm.get(cand_name, {})
            cand_fps = raw_idle_fps.get(cand_name, [])
            if not cand.get("ok") or len(cand_fps) != cand["reps"]:
                continue
            if cand.get("visible_idle_trimmed_reps", 0) < cand["reps"]:
                continue
            cand_fp = cand["phases"]["visible_idle"]["phys_footprint_median"]
            restore_ok = cand["restore_ns_max"] <= 100_000_000
            consistent_reps = len(cand_fps) == len(base_fps) and all(c < b for c, b in zip(cand_fps, base_fps))
            if base_fp and cand_fp and restore_ok and consistent_reps:
                saved = base_fp - cand_fp
                if saved >= 1_048_576 and (saved / base_fp) >= 0.05:
                    decision = f"ADOPT_{cand_name.upper()}"
                    reason = f"{cand_name} trimmed owned backing and saved {saved} B ({saved / base_fp * 100:.2f}%) consistently across all reps with restore_max={cand['restore_ns_max']} ns <= 100 ms."
                    break
    return {
        "lane": lane,
        "arms": by_arm,
        "policy_decision": decision,
        "reason": reason,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Run matched >=3-rep #141 Mac Rest & Residency trials")
    ap.add_argument("--metal-bin", required=True, help="Path to compiled vein_desktop_gate binary")
    ap.add_argument("--cpu-bin", default=None, help="Optional path to compiled cpu_rest_probe binary")
    ap.add_argument("--reps", type=int, default=3, help="Repetitions per arm (default: 3)")
    ap.add_argument("--dwell-ms", type=int, default=10500, help="Visible-idle dwell window in ms (default: 10500)")
    ap.add_argument("--hidden-ms", type=int, default=1500, help="Hidden dwell window in ms (default: 1500)")
    ap.add_argument("--json-out", default=None, help="Optional output JSON report")
    args = ap.parse_args()

    if args.dwell_ms < 10000:
        ap.error("--dwell-ms must cover the 10s threshold")
    if args.reps < 3:
        ap.error("--reps must be >= 3 for matched trials")

    results: dict[str, Any] = {"reps": args.reps, "dwell_ms": args.dwell_ms, "hidden_ms": args.hidden_ms, "lanes": {}}

    metal_trials = []
    for rep in range(args.reps):
        order = ARMS[rep % 3:] + ARMS[:rep % 3]
        for arm_name, idle_ms in order:
            print(f"[metal rep={rep+1}/{args.reps}] arm={arm_name} idle_ms={idle_ms}", flush=True)
            t = run_single_trial(args.metal_bin, "metal", arm_name, idle_ms, args.dwell_ms, args.hidden_ms)
            metal_trials.append(t)
            if not t["ok"]:
                print(f"FAIL metal rep={rep+1} arm={arm_name}: exit={t['exit_code']} tail={t['tail_lines']} err={t['stderr']}", file=sys.stderr)
    results["lanes"]["metal"] = {
        "summary": summarize_lane("metal", metal_trials),
        "trials": metal_trials,
    }

    if args.cpu_bin:
        cpu_trials = []
        for rep in range(args.reps):
            order = ARMS[rep % 3:] + ARMS[:rep % 3]
            for arm_name, idle_ms in order:
                print(f"[cpu rep={rep+1}/{args.reps}] arm={arm_name} idle_ms={idle_ms}", flush=True)
                t = run_single_trial(args.cpu_bin, "cpu", arm_name, idle_ms, args.dwell_ms, args.hidden_ms)
                cpu_trials.append(t)
                if not t["ok"]:
                    print(f"FAIL cpu rep={rep+1} arm={arm_name}: exit={t['exit_code']} tail={t['tail_lines']} err={t['stderr']}", file=sys.stderr)
        results["lanes"]["cpu"] = {
            "summary": summarize_lane("cpu", cpu_trials),
            "trials": cpu_trials,
        }

    print("\n=== #141 MATCHED TRIAL SUMMARY ===")
    all_ok = True
    for lane_name, lane_data in results["lanes"].items():
        s = lane_data["summary"]
        print(f"Lane: {lane_name} -> decision={s['policy_decision']} ({s['reason']})")
        for arm_name, _ in ARMS:
            a = s["arms"][arm_name]
            if not a.get("ok"):
                all_ok = False
                print(f"  {arm_name}: FAILED")
                continue
            p_act = a["phases"]["active"]
            p_idle = a["phases"]["visible_idle"]
            p_hid = a["phases"]["hidden"]
            p_res = a["phases"]["restored"]
            print(
                f"  {arm_name}: active_fp={p_act['phys_footprint_median']} "
                f"idle_fp={p_idle['phys_footprint_median']} hidden_fp={p_hid['phys_footprint_median']} "
                f"restored_fp={p_res['phys_footprint_median']} uma_idle={p_idle['gpu_uma_dirty_median']} "
                f"restore_med_ns={a['restore_ns_median']} cpu_med={a['cpu_pct_median']}"
            )

    if args.json_out:
        Path(args.json_out).write_text(json.dumps(results, indent=2, sort_keys=True) + "\n")
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
