"""Validate observations at the consumer and optional receipt trace seams."""
from pathlib import Path
import sys


def require(test, message):
    if not test:
        sys.exit(f"{path.name}: {message}")


def fields(line, skip=2):
    return dict(field.split("=") for field in line.split()[skip:])


def first_drawable(phase, interval, drawables, samples):
    # Metal callbacks can arrive out of order, even after the next checkpoint.
    start = interval["start_ns"]
    end = start + (interval["us"] + 1) * 1000
    shown = [(ns, value) for ns, value in drawables if start <= ns < end]
    require(shown, f"missing first drawable {phase}")
    ns, value = min(shown)
    _, latest = max((sample for sample in samples if sample[0] <= ns), default=(0, 0))
    require(value == latest, f"stale first drawable {phase}")
    return ns, value


if len(sys.argv) < 2:
    sys.exit("Expected one or more cover logs")

for name in sys.argv[1:]:
    path = Path(name)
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
    for line in lines:
        if line.startswith("sample "):
            sample = fields(line)
            now = int(sample["ns"])
            if samples and not line.startswith("sample restore "):
                require(400_000_000 < now - samples[-1][0] < 600_000_000, "changed 500 ms cadence")
            samples.append((now, int(sample["value"])))
        elif line.startswith("drawable "):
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
    if metered:
        for phase, before in (("partial", "resized"), ("uncover", "restored")):
            if phase not in intervals:
                continue
            if stock and not periodic and not intervals[phase]["submits"]:
                continue
            presented_ns, value = first_drawable(phase, intervals[phase], drawables, samples)
            if stock:
                continue
            match = [line for line in lines if line.startswith("accept " + phase + " ")]
            require(len(match) == 1, f"missing first accepted {phase}")
            accepted = {k: int(v) for k, v in fields(match[0]).items()}
            # The main thread emits the first accept immediately before its VEIN_FRAME.
            records = events[phase]
            receipts = [line for line in records if line.startswith("VEIN_FRAME ")]
            require(receipts and len(receipts) == intervals[phase]["accepts"] and match[0] in records
                    and records.index(match[0]) < records.index(receipts[0]), f"unmatched receipt {phase}")
            require(int(fields(receipts[0], skip=1)["presented_ns"]) == presented_ns and accepted["value"] == value
                    and presented_ns < intervals[phase]["start_ns"] + (accepted["us"] + 1) * 1000,
                    f"unconfirmed first drawable {phase}")
            old = intervals[before]
            require(accepted["previous_ax"] == old["ax"] and (not periodic or old["ax"] < old["value"]),
                    f"AX advanced early {phase}")
            require(accepted["value"] == accepted["current"] >= old["value"], f"stale {phase}")
            require(0 < accepted["us"] < 200_000, f"late {phase}")
            require(intervals[phase]["accepts"] > 0 and intervals[phase]["ax"] >= accepted["value"],
                    f"no published {phase}")
    if metered and not stock:
        require(sum(r["accepts"] for r in intervals.values()) == sum(line.startswith("VEIN_FRAME ") for line in lines),
                "unmatched accepted frame")
        for phase in ("covered", "resize", "resized", "restored"):
            if phase in intervals:
                require(not intervals[phase]["accepts"], f"unexpected acceptance in {phase}")
        require(intervals["cover"]["ax"] == intervals["covered"]["ax"] == intervals["resized"]["ax"],
                "AX changed under cover")
        if periodic:
            require(intervals["hidden"]["ax"] == intervals["restored"]["ax"], "AX changed on hidden restore")
    print(path.name, "OK")
