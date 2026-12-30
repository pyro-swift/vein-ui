"""Validate observations at the consumer and optional receipt trace seams."""
import argparse
from pathlib import Path
import subprocess
import sys


def require(test, message):
    if not test:
        sys.exit(f"{path.name}: {message}")


def fields(line, skip=2):
    return dict(field.split("=") for field in line.split()[skip:])


def latest_at(samples, ns):
    return max((value for when, value in samples if when <= ns), default=0)


def presentations(phase, interval, drawables, samples):
    # Metal callbacks can arrive out of order, even after the next checkpoint.
    start = interval["start_ns"]
    end = start + (interval["us"] + 1) * 1000
    shown = [(ns, value) for ns, value in drawables if start <= ns < end]
    require(shown, f"missing first drawable {phase}")
    shown.sort()
    ns, value = shown[0]
    require(value == latest_at(samples, ns), f"stale first drawable {phase}")
    return shown


def check_receipts(phase, interval, old, records, shown, samples, research):
    start = interval["start_ns"]
    receipts = [line for line in records if line.startswith("VEIN_FRAME ")]
    accepts = [line for line in records if line.startswith("accept ")]
    published = [line for line in records if line.startswith("publish ")]
    require(receipts and len(receipts) == interval["accepts"], f"unmatched receipt {phase}")
    require(accepts and records.index(accepts[0]) < records.index(receipts[0]), f"missing first accepted {phase}")

    # Historical runs timed only the first acceptance. They cannot demonstrate recovery.
    timed = "ns" in fields(accepts[0])
    if timed:
        order = [line.split()[0] for line in records if line.startswith(("accept ", "VEIN_FRAME ", "publish "))]
        require(order == ["accept", "VEIN_FRAME", "publish"] * len(receipts), f"incomplete receipt sequence {phase}")
        require(len(shown) == len(receipts), f"unmatched drawable {phase}")
    else:
        require(len(accepts) == 1 and not published, f"incomplete receipt sequence {phase}")

    previous_ax = old["ax"]
    require(not samples or previous_ax < old["value"], f"AX advanced early {phase}")
    previous_time = start
    recovery = None
    for index, line in enumerate(accepts):
        accepted = {k: int(v) for k, v in fields(line).items()}
        presented, value = shown[index]
        label = "first drawable" if index == 0 else "next drawable"
        require(int(fields(receipts[index], skip=1)["presented_ns"]) == presented
                and value == accepted["value"] and previous_time <= presented
                and presented < start + (accepted["us"] + 1) * 1000, f"unconfirmed {label} {phase}")
        require(accepted["previous_ax"] == previous_ax, f"AX advanced early {phase}")
        current = accepted["current"]
        delivered = old["value"] + sum(s.startswith("sample ") for s in records[:records.index(line)])
        require(current == delivered, f"wrong current {phase}")
        if index == 0:
            require(0 < accepted["us"] < 200_000, f"late {phase}")
        if value != current:
            reason = f"stale {phase} at receipt"
            require(research and samples and index == 0 and current == value + 1, reason)
            require(timed and len(receipts) >= 2, reason + ", missing timed catch-up")
            require(presented < samples[current - 1][0] < accepted["ns"], f"arrival time {phase}")
            recovery = current
        if recovery and index == 1:
            require(value == recovery, f"missing immediate catch-up {phase}")
        if timed:
            publication = {k: int(v) for k, v in fields(published[index]).items()}
            received = accepted["ns"]
            require(presented <= received <= publication["ns"]
                    and (received - start) // 1000 == accepted["us"], f"invalid receipt time {phase}")
            require(value == latest_at(samples, presented), f"stale {label} {phase}")
            require(current == latest_at(samples, received), f"wrong current {phase}")
            require(publication["ax"] == value, f"wrong AX publication {phase}")
            if index == 0 or (recovery and index == 1):
                require(publication["ns"] < start + 200_000_000, f"late publication {phase}")
            previous_time = publication["ns"]
            previous_ax = value
        else:
            # A historical receipt has only a truncated phase-relative microsecond.
            lower = start + accepted["us"] * 1000
            require(latest_at(samples, lower) <= current <= latest_at(samples, lower + 999),
                    f"wrong current {phase}")
    require(timed or not research, f"missing receipt times {phase}")
    require(interval["ax"] == previous_ax if timed else interval["ax"] >= shown[0][1], f"no published {phase}")
    if recovery:
        return f"stale {phase} at receipt ({shown[0][1]} -> {recovery}), confirmed recovery within 200 ms"


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--research", action="store_true", help="check trial recovery separately from receipt freshness")
parser.add_argument("logs", type=Path, nargs="+")
args = parser.parse_args()

for path in args.logs:
    profile, _, mode = path.name.rpartition("-")
    require(profile in ("stock", "ws", "stock-meter", "receipt-meter", "trial")
            and mode in ("idle.log", "periodic.log"), "unknown profile or mode")
    periodic = mode == "periodic.log"
    stock = profile in ("stock", "stock-meter")
    trial = profile == "trial"
    metered = profile in ("stock-meter", "receipt-meter", "trial")
    lines = path.read_text().splitlines()
    require(any(line.startswith("submit ") for line in lines) == metered
            and any(line.startswith("VEIN_FRAME ") for line in lines) == (metered and not stock),
            "profile or mode mismatch")
    # A main-thread checkpoint closes the named phase.
    intervals, events = {}, {}
    start = 0
    for i, line in enumerate(lines):
        if line.startswith("interval "):
            phase = line.split()[1]
            require(phase not in intervals, f"duplicate interval {phase}")
            intervals[phase] = {k: int(v) for k, v in fields(line).items()}
            events[phase] = lines[start:i]
            start = i + 1
    require(lines and "stale=refused" in lines[-1], "retired owner accepted or incomplete run")
    require("Closed covered key_changes=0" in lines[start:], "focus changed before close")
    phases = ["exposed", "cover", "covered", "resize", "resized", "partial"]
    if periodic:
        phases.extend(["order-out", "hidden", "restore", "restored", "uncover"])
    phases.append("closing")
    require(list(intervals) == ["warmup"] + phases, "missing interval or wrong interval order")
    for phase in phases:
        r = intervals[phase]
        exposed = phase in ("exposed", "partial", "uncover")
        hidden = phase in ("order-out", "hidden")
        require(r["visible"] == (not hidden) and r["paused"] == hidden and r["exposed"] == exposed, phase)
        if phase != "exposed":
            require(r["sibling"] and not r["key"], f"target took focus during {phase}")
        if phase == "hidden":
            require(r["us"] >= 1_000_000, "short hidden observation")
            require(not any(r[k] for k in ("samples", "turns", "draws", "submits", "accepts")), "hidden work")
        if phase == "restore":
            require(r["samples"] == 1, "ordinary sampling did not resume")
        if phase == "resized":
            require(r["width"] == 350, "resize missing")
        if phase in ("exposed", "covered", "resized", "restored"):
            require(r["us"] >= 1_000_000, f"short {phase}")
            require(r["samples"] in (2, 3) if periodic else r["samples"] == 0, f"cadence {phase}")
            if phase == "exposed" or stock:
                require(r["draws"] == r["samples"], f"extra draws {phase}")
            elif trial:
                require(r["draws"] <= r["samples"] and r["turns"] <= r["samples"] + 1, f"repeated work {phase}")
                require(not any(r[k] for k in ("submits", "retries", "accepts")), f"submitted {phase}")
            else:
                require(r["draws"] > r["samples"] + 5, f"control no longer retries {phase}")
                if metered:
                    require(r["retries"] > 5 and r["zero"] > 5 and not (r["accepts"] or r["timeout"]),
                            f"retry cause changed {phase}")
    samples, drawables = [], []
    for phase, records in events.items():
        interval = intervals[phase]
        prior = len(samples)
        for line in records:
            if line.startswith(("sample ", "accept ", "publish ", "submit ")):
                require(line.split()[1] == phase, f"event phase {phase}")
            if line.startswith("sample "):
                sample = fields(line)
                now, value = int(sample["ns"]), int(sample["value"])
                require(value == len(samples) + 1, f"sample sequence {phase}")
                require(0 <= now - interval["start_ns"] < (interval["us"] + 1) * 1000, f"sample time {phase}")
                if samples and phase != "restore":
                    require(400_000_000 < now - samples[-1][0] < 600_000_000, "changed 500 ms cadence")
                samples.append((now, value))
        require(len(samples) - prior == interval["samples"] and len(samples) == interval["value"],
                f"sample count {phase}")
    for line in lines:
        if line.startswith("drawable "):
            drawable = fields(line, skip=1)
            drawables.append((int(drawable["presented_ns"]), int(drawable["value"])))
    require(bool(samples) == periodic, "subscription mismatch")
    if trial:
        for phase, records in events.items():
            wakes = records.count("Exposure wake")
            if phase == "warmup":
                # Startup can also order in before AppKit reports first exposure.
                require(wakes <= 1, "repeated startup wake")
            elif phase in ("partial", "uncover"):
                require(wakes == 1, f"expected one wake during {phase}")
                require(not any(s.startswith("accept ") for s in records[:records.index("Exposure wake")]),
                        f"late wake during {phase}")
            else:
                require(not wakes, f"unexpected wake during {phase}")
        require("Exposure wake" not in lines[start:], "wake after closing")
        if not periodic:
            require(not (intervals["covered"]["turns"] or intervals["resized"]["turns"]), "idle returns")
    if metered and stock:
        require(intervals["covered"]["submits"] == intervals["covered"]["samples"], "unexpected stock submits")
        require(intervals["covered"]["zero"] == intervals["covered"]["samples"], "stock zero times")
    negatives = []
    if metered:
        for phase, before in (("partial", "resized"), ("uncover", "restored")):
            if phase not in intervals:
                continue
            if stock and not periodic and not intervals[phase]["submits"]:
                continue
            shown = presentations(phase, intervals[phase], drawables, samples)
            if not stock:
                result = check_receipts(phase, intervals[phase], intervals[before], events[phase],
                                        shown, samples, args.research and trial)
                if result:
                    negatives.append(result)
    if metered and not stock:
        checker = Path(__file__).parents[1] / "blood26-mac-receipts/check_accepted_frames.py"
        require(subprocess.run([sys.executable, checker, path]).returncode == 0, "invalid accepted frame")
        require(sum(r["accepts"] for r in intervals.values()) == sum(line.startswith("VEIN_FRAME ") for line in lines),
                "unmatched accepted frame")
        for phase in ("covered", "resize", "resized", "hidden", "restore", "restored"):
            if phase in intervals:
                require(not intervals[phase]["accepts"], f"unexpected acceptance in {phase}")
                require(not any(s.startswith(("accept ", "publish ", "VEIN_FRAME ")) for s in events[phase]),
                        f"unexpected receipt or publication under cover during {phase}")
        require(all(intervals[p]["ax"] == intervals["cover"]["ax"] for p in ("covered", "resize", "resized")),
                "AX changed under cover")
        if periodic:
            require(all(intervals[p]["ax"] == intervals["hidden"]["ax"] for p in ("restore", "restored")),
                    "AX changed on hidden restore")
    if args.research and trial:
        outcome = ", ".join(negatives) if negatives else "current on this run"
        print(path.name, "RESEARCH ONLY, PRODUCTION REJECTED,", outcome)
    else:
        print(path.name, "OK")
