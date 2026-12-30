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


def overlap(lines, insert, key_time, timestamp, done):
    # The accepted second r must follow the refresh's own arm. The first
    # receipt event after insertion must settle it, without a replacement.
    require(insert >= 3 and lines[insert - 3].startswith("REFRESH len=5 rev=6 "), "refresh")
    arm = re.fullmatch(r"ARM at=(\d+)", lines[insert - 2])
    require(lines[insert - 1].startswith("KEY "), "key must follow the refresh arm")
    receipts = ((i, line) for i, line in enumerate(lines)
                if i > insert and line.startswith(("ARM ", "DISPLAY ")))
    pattern = r"DISPLAY presented=(\d+) now=(\d+)"
    settled, display = take(receipts, pattern + (r" arm=(\d+)" if done else ""))
    require(arm and int(arm[1]) < int(timestamp) < int(display[1]), "no measured overlap")
    if done:
        require(int(arm[1]) < int(key_time), "target key predates the refresh arm")
        require(display[3] == arm[1] and int(done) < int(display[1]) <= int(display[2]),
                "client acceptance outside the settled refresh")
    return settled, display[1], f"arm={arm[1]} insert={timestamp} display={display[1]}"


def check(profile, log, baseline, synchronized):
    # One child per trial. Its AX result precedes the captured child log.
    ax, _, trace = log.partition("\n")
    require(ax.startswith(f"{profile} 120 0 ["), profile)
    lines = [line.rsplit(": ", 1)[-1] for line in trace.splitlines()]
    # Key production can run ahead of delivery. Match each admission to its
    # timestamp and finish its callback before the next admission.
    inputs = ((i, line) for i, line in enumerate(lines) if line.startswith(("KEY ", "INSERT ")))
    effects = ((i, line) for i, line in enumerate(lines)
               if line.startswith(("ROUTE ", "DENY ", "POP ", "EDITOR ", "EDIT ", "QUERY ")))
    value = ""
    previous = 0
    codes = [48] * 5 + [13, 31, 15, 40, 14, 15, 49, 29]
    for char, code in zip("\t" * 5 + "Worker 0", codes):
        source, key = take(inputs, r"KEY ts=(\d+)" + (f" code={code}" if synchronized else ""))
        if synchronized:
            require(int(key[1]) > previous, "repeated or reordered source timestamp")
            previous = int(key[1])
        if synchronized and char == "W":
            anchor = iter(enumerate(lines[source-3:source]))
            _, refresh = take(anchor, r"REFRESH len=0 rev=1 tick=(\d+)")
            tick = int(refresh[1])
            _, arm = take(anchor, r"ARM at=(\d+)")
            _, receipt = take(anchor, rf"DISPLAY presented=(\d+) now=(\d+) arm={arm[1]}")
            require(admitted < source - 3 and int(arm[1]) < int(receipt[1]) <= int(receipt[2]) < int(key[1]),
                    "prefix must follow the focused empty refresh")
        second_r = char == "r" and value == "Worke"
        if char in "\t ":
            admitted, _ = take(effects, rf"ROUTE kind=7 t={key[1]} presented=\d+")
        else:
            payload = f"byte={ord(char)}" if synchronized else f"fixture_r={int(char == 'r')}"
            stamp = r" done=(\d+)" if synchronized else ""
            source, commit = take(inputs, rf"INSERT ts=(\d+) len=1 accepted=1 composed=0 {payload}{stamp}")
            done = commit[2] if synchronized else None
            require(int(key[1]) <= int(commit[1]), "insert predates key")
            if synchronized:
                require(int(commit[1]) <= int(done), "acceptance predates the insert")
                previous = int(done)
            if synchronized and second_r:
                tick += 1
                require(lines[source-3] == f"REFRESH len=5 rev=6 tick={tick}", "missed next refresh")
            if second_r:
                settled, display, timing = overlap(lines, source, key[1], commit[1], done)
            if baseline and second_r:
                denied, _ = take(effects, f"DENY kind=16 t={commit[1]} presented=0 "
                                          "identity=true pending=true focused=true")
                require(source < denied < settled, "refusal outside pending receipt")
                take(effects, f"POP len=1 {payload}")
                continue
            admitted, route = take(effects, rf"ROUTE kind=16 t={commit[1]} presented=(\d+)")
            if synchronized and second_r:
                require(settled < admitted and route[1] == display, "unsettled admission")
            take(effects, f"POP len=1 {payload}")
        require(source < admitted, "admission before input")
        if char == "\t":
            continue

        value += char
        expected = str("Worker 0".startswith(value)).lower()
        dropped = str("Worke 0".startswith(value)).lower()
        prefix = f"len={len(value)} expected={expected} dropped={dropped}"
        if synchronized:
            take(effects, f"EDITOR search=true {prefix}")
        edit, _ = take(effects, f"EDIT {prefix}")
        if len(value) == 6:  # The second r or, in the recorded refusal, Space.
            require(settled < edit, "sixth edit before display")
        complete = str(value == "Worker 0").lower()
        target = str(value == "Worke 0").lower()
        if synchronized:
            take(effects, f"QUERY {prefix} rev={len(value) + 1} tick={tick}")
        else:
            take(effects, rf"QUERY len={len(value)} rev={len(value) + 1} tick=\d+ complete={complete} target={target}")

    require(not any(inputs) and not any(effects), "extra input or delivery")
    require(ax.endswith(f" match {complete} read {value}"), "independent AXValue")
    if synchronized:
        result = re.fullmatch(rf"{profile} 120 0 \[(\d+(?:, \d+)*)\] match {complete} read {value}", ax)
        require(result, "producer result")
        offsets = [int(offset) for offset in result[1].split(", ")]
        require(len(offsets) == 8 and offsets == sorted(set(offsets)), "eight ordered posts")
    print(f"{profile} {timing} edits={len(value)} {ax.split('] ')[-1]}")


parser = argparse.ArgumentParser()
parser.add_argument("log", type=Path)
parser.add_argument("--baseline", action="store_true", help="require the recorded failure on each profile")
parser.add_argument("--synchronized", action="store_true", help="require the live candidate or control probes")
args = parser.parse_args()
parts = re.split(r"^result ", args.log.read_text(), flags=re.MULTILINE)
require(len(parts) == 3 and not parts[0].strip(), "expected exactly two children")
for profile, item in zip(("ordinary", "outline"), parts[1:]):
    check(profile, item, args.baseline, args.synchronized)
