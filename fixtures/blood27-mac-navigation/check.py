"""Require both E01 control profiles to reproduce three pending named-key refusals."""
import argparse
from collections import deque
from pathlib import Path
import re


def require(ok, why):
    if not ok:
        raise SystemExit(f"Incomplete or unexpected navigation trace: {why}")


def take(lines, pattern):
    line = lines.popleft() if lines else "<end>"
    match = re.fullmatch(pattern, line)
    require(match, f"expected {pattern}, got {line}")
    return tuple(map(int, match.groups()))


# Preserve this system diagnostic in the recording. It is not a Runner event.
IMK = re.compile(r"[\d.: -]+ kit-consumer\[\d+:\d+\] error messaging the mach port for IMKCFRunLoopWakeUpReliable")
SOURCE = re.compile(r"^(?:pkg/ui/(?:app/runner|view)|consumer/window-task-monitor/exam)\.blood:\d+: ")


def trial(profile, child, previous):
    summary, end, trace = child.partition(f"\nEND {profile}\n")
    require(end, profile)
    ax = deque(summary.splitlines())
    take(ax, profile)
    events = deque(SOURCE.sub("", line) for line in trace.splitlines() if not IMK.fullmatch(line))
    results = []
    value = ""
    tick = 0
    next_post = 0

    def arm():
        armed, = take(events, r"ARM at=(\d+)")
        require(armed > previous, "stale or reordered arm")
        return armed

    def settle(armed, key=0):
        nonlocal previous, presented
        presented, now = take(events, rf"DISPLAY presented=(\d+) now=(\d+) arm={armed}")
        require(max(armed, key) < presented <= now, "missed presentation or key overlap")
        previous = now

    def refresh():
        nonlocal tick
        tick += 1
        take(events, f"REFRESH len={len(value)} rev={len(value)+1} tick={tick}")
        return arm()

    def stroke(code, name, *, shift=False, edit="", denied=""):
        nonlocal previous, value, next_post
        value += edit
        focus = "AXTextField [Search jobs]" if name == "Search jobs" else f"AXButton [{name}]"
        if name == "Search jobs" and value:
            focus += f" value=[{value}]"
        expected = re.escape(focus)
        if name == "Search jobs" and not value:
            # The original producer's [] was ambiguous. Only assert focus here.
            expected += r" value=(?:\[\]|unavailable\(\.noValue\))"
        if denied:
            take(ax, f"BEFORE {expected}")
            armed = refresh()
        offset, = take(ax, rf"POST code={code} shift={str(shift).lower()} ms=(\d+) after={expected}")
        require(offset >= next_post if next_post else offset == 0, "unexpected producer cadence")
        next_post = offset + (230 if code == 48 else 120)
        key, = take(events, rf"KEY ts=(\d+) code={code}")
        require(key > previous, "source predates settlement")
        previous = key
        if denied:
            require(armed < key, "key predates refresh arm")
            take(events, f"DENY kind=7 t={key} presented=0 identity=true pending=true focused=true")
            settle(armed, key)
            results.append(f"{profile} {denied} refused tick={tick} arm={armed} key={key} "
                           f"display={presented} unchanged={focus}")
            return

        if edit and code != 49:
            insert, done = take(events, rf"INSERT ts=(\d+) len=1 accepted=1 composed=0 byte={ord(edit)} done=(\d+)")
            require(key <= insert <= done, "invalid commit timing")
            previous = done
            take(events, f"ROUTE kind=16 t={insert} presented={presented}")
            take(events, f"POP len=1 byte={ord(edit)}")
        else:
            take(events, f"ROUTE kind=7 t={key} presented={presented}")
        if edit:
            expected = str("Worker 0".startswith(value)).lower()
            dropped = str("Worke 0".startswith(value)).lower()
            prefix = f"len={len(value)} expected={expected} dropped={dropped}"
            take(events, f"EDITOR search=true {prefix}")
            take(events, f"EDIT {prefix}")
            take(events, f"QUERY {prefix} rev={len(value)+1} tick={tick}")
        settle(arm())

    # The initial reveal may retire the very first submission. All later
    # displays must settle the exact preceding arm, including each control.
    presented = 0
    initial = arm()
    if events and events[0].startswith("ARM "):
        previous = initial
        initial = arm()
    settle(initial)
    while events and events[0].startswith(("ARM ", "REFRESH ")):
        settle(refresh() if events[0].startswith("REFRESH ") else arm())
    require(tick > 0, "setup must follow a displayed refresh")
    search = "Search jobs"
    for name in ("Workers", "Utilization", "Process exam", "Dark mode"):
        stroke(48, name)
    # The fourth setup focus check can straddle a complete, input-free
    # refresh. Only the following arm may enclose the single target key.
    if len(events) >= 3 and events[0].startswith("REFRESH ") and events[2].startswith("DISPLAY "):
        settle(refresh())
        results.append(f"{profile} setup settled without input tick={tick}")
    stroke(48, "Dark mode", denied="Tab")
    stroke(48, "Process exam", shift=True)
    stroke(48, "Dark mode")
    stroke(48, search)
    stroke(48, search, shift=True, denied="Shift-Tab")
    stroke(48, "Clear")
    stroke(48, search, shift=True)
    settle(refresh())
    for code, char in zip((13, 31, 15, 40, 14, 15), "Worker"):
        stroke(code, search, shift=char == "W", edit=char)
    stroke(49, search, denied="Space")
    stroke(29, search, edit="0")
    stroke(49, search, edit=" ")
    take(ax, f"STATUS Sample {tick}   ·   Confirmed 0")
    require(not ax and not events, "extra input, receipt or effect")
    results.append(f"{profile} settled first_focus=Workers moves=8 edits={len(value)} AXValue=[{value}] confirmed=0")
    return previous, results


def check(log):
    results = []
    children = re.split(r"^BEGIN ", log, flags=re.M)
    require(len(children) == 3 and not children[0], "two children")
    previous = 0
    for profile, child in zip(("ordinary", "outline"), children[1:]):
        previous, lines = trial(profile, child, previous)
        results.extend(lines)
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    args = parser.parse_args()
    for result in check(args.log.read_text()):
        print(result)
