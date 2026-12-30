"""Validate observations at the consumer and optional receipt trace seams."""
from pathlib import Path
import sys


def require(test, message):
    if not test:
        sys.exit(f"{path.name}: {message}")


def fields(line):
    return dict(field.split("=") for field in line.split()[2:])


if len(sys.argv) < 2:
    sys.exit("Expected one or more cover logs")

for name in sys.argv[1:]:
    path = Path(name)
    lines = path.read_text().splitlines()
    periodic = name.endswith("-periodic.log")
    stock = path.name.startswith("stock")
    trial = path.name.startswith("trial")
    metered = trial or "meter" in path.name
    intervals = {line.split()[1]: {k: int(v) for k, v in fields(line).items()}
                 for line in lines if line.startswith("interval ")}
    require(lines and "stale=refused" in lines[-1], "retired owner accepted or incomplete run")
    for phase in ["exposed", "cover", "covered", "resize", "resized", "partial", "closing"] + (
            ["order-out", "hidden", "restore", "restored", "uncover"] if periodic else []):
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
    require(len(intervals) == (13 if periodic else 8), "missing interval")
    last = None
    for line in lines:
        if line.startswith("sample "):
            now = int(fields(line)["ns"])
            if last and not line.startswith("sample restore "):
                require(400_000_000 < now - last < 600_000_000, "changed 500 ms cadence")
            last = now
    require(bool(last) == periodic, "subscription mismatch")
    if trial:
        # Startup can also order in before AppKit reports first exposure.
        warm = next(i for i, line in enumerate(lines) if line.startswith("interval warmup "))
        require(lines[:warm].count("Exposure wake") <= 1, "repeated startup wake")
        require(lines[warm:].count("Exposure wake") == (2 if periodic else 1), "wrong number of wakes")
        if not periodic:
            require(not (intervals["covered"]["turns"] or intervals["resized"]["turns"]), "idle returns")
    if metered and stock:
        require(intervals["covered"]["submits"] == intervals["covered"]["samples"], "unexpected stock submits")
        require(intervals["covered"]["zero"] == intervals["covered"]["samples"], "stock zero times")
    if metered and not stock:
        require(sum(r["accepts"] for r in intervals.values()) == sum(line.startswith("VEIN_FRAME ") for line in lines),
                "unmatched accepted frame")
        for phase, before in (("partial", "resized"), ("uncover", "restored")):
            if phase not in intervals:
                continue
            match = [fields(line) for line in lines if line.startswith("accept " + phase + " ")]
            require(len(match) == 1, f"missing first accepted {phase}")
            accepted = {k: int(v) for k, v in match[0].items()}
            old = intervals[before]
            require(accepted["previous_ax"] == old["ax"] and (not periodic or old["ax"] < old["value"]),
                    f"AX advanced early {phase}")
            require(accepted["value"] == accepted["current"] >= old["value"], f"stale {phase}")
            require(0 < accepted["us"] < 200_000, f"late {phase}")
            require(intervals[phase]["accepts"] > 0 and intervals[phase]["ax"] >= accepted["value"],
                    f"no published {phase}")
        for phase in ("covered", "resize", "resized", "restored"):
            if phase in intervals:
                require(not intervals[phase]["accepts"], f"unexpected acceptance in {phase}")
        require(intervals["cover"]["ax"] == intervals["covered"]["ax"] == intervals["resized"]["ax"],
                "AX changed under cover")
        if periodic:
            require(intervals["hidden"]["ax"] == intervals["restored"]["ax"], "AX changed on hidden restore")
    print(path.name, "OK")
