"""Check both complete, PID-targeted E01 traces. Missing overlap is inconclusive."""
import argparse
from pathlib import Path
import re


def require(condition, reason):
    if not condition:
        raise SystemExit(f"Incomplete or unexpected E01 trace: {reason}")


def take(events, pattern):
    index, event = next(events, (-1, "<end>"))
    match = re.fullmatch(pattern, event)
    require(match, f"expected {pattern}, got {event}")
    return index, match


def overlap(lines, insert, timestamp):
    # The accepted second r must follow the refresh's own arm. The first
    # receipt event after insertion must settle it, without a replacement.
    require(insert >= 3 and lines[insert - 3].startswith("REFRESH len=5 rev=6 "), "refresh")
    arm = re.fullmatch(r"ARM at=(\d+)", lines[insert - 2])
    require(lines[insert - 1].startswith("KEY "), "key must follow the refresh arm")
    receipts = ((i, line) for i, line in enumerate(lines)
                if i > insert and line.startswith(("ARM ", "DISPLAY ")))
    settled, display = take(receipts, r"DISPLAY presented=(\d+) now=\d+")
    require(arm and int(arm[1]) < int(timestamp) < int(display[1]), "no measured overlap")
    return settled, f"arm={arm[1]} insert={timestamp} display={display[1]}"


def check(profile, log, baseline):
    # One child per trial. Its AX result precedes the captured child log.
    ax, _, trace = log.partition("\n")
    require(ax.startswith(f"{profile} 120 0 ["), profile)
    lines = [line.rsplit(": ", 1)[-1] for line in trace.splitlines()]
    # Key production can run ahead of delivery. Match each admission to its
    # timestamp and finish its callback before the next admission.
    inputs = ((i, line) for i, line in enumerate(lines) if line.startswith(("KEY ", "INSERT ")))
    effects = ((i, line) for i, line in enumerate(lines)
               if line.startswith(("ROUTE ", "DENY ", "POP ", "EDIT ", "QUERY ")))
    value = ""
    for char in "\t" * 5 + "Worker 0":
        source, key = take(inputs, r"KEY ts=(\d+)")
        second_r = char == "r" and value == "Worke"
        if char in "\t ":
            admitted, _ = take(effects, rf"ROUTE kind=7 t={key[1]} presented=\d+")
        else:
            marker = int(char == "r")
            source, commit = take(inputs, rf"INSERT ts=(\d+) len=1 accepted=1 composed=0 fixture_r={marker}")
            require(int(key[1]) <= int(commit[1]), "insert predates key")
            if second_r:
                settled, timing = overlap(lines, source, commit[1])
            if baseline and second_r:
                denied, _ = take(effects, f"DENY kind=16 t={commit[1]} presented=0 "
                                          "identity=true pending=true focused=true")
                require(source < denied < settled, "refusal outside pending receipt")
                take(effects, f"POP len=1 fixture_r={marker}")
                continue
            admitted, _ = take(effects, rf"ROUTE kind=16 t={commit[1]} presented=\d+")
            take(effects, f"POP len=1 fixture_r={marker}")
        require(source < admitted, "admission before input")
        if char == "\t":
            continue

        value += char
        expected = str("Worker 0".startswith(value)).lower()
        dropped = str("Worke 0".startswith(value)).lower()
        edit, _ = take(effects, f"EDIT len={len(value)} expected={expected} dropped={dropped}")
        if len(value) == 6:  # The second r or, in the recorded refusal, Space.
            require(settled < edit, "sixth edit before display")
        complete = str(value == "Worker 0").lower()
        target = str(value == "Worke 0").lower()
        take(effects, rf"QUERY len={len(value)} rev={len(value) + 1} tick=\d+ complete={complete} target={target}")

    require(not any(inputs) and not any(effects), "extra input or delivery")
    require(ax.endswith(f" match {complete} read {value}"), "independent AXValue")
    print(f"{profile} {timing} edits={len(value)} {ax.split('] ')[-1]}")


parser = argparse.ArgumentParser()
parser.add_argument("log", type=Path)
parser.add_argument("--baseline", action="store_true", help="require the recorded failure on each profile")
args = parser.parse_args()
parts = re.split(r"^result ", args.log.read_text(), flags=re.MULTILINE)
require(len(parts) == 3 and not parts[0].strip(), "expected exactly two children")
for profile, item in zip(("ordinary", "outline"), parts[1:]):
    check(profile, item, args.baseline)
