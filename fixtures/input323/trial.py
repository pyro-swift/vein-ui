"""Classify application outcomes only. No receipt or display inference."""
import argparse
import json
import re
import sys
from pathlib import Path


def classify(key, text, start, event, end):
    if not start < event < end:
        return "missed"
    if not text:
        return "lost"
    if text == key:
        return "once"
    return "duplicate" if text == key * len(text) else "unexpected"


def outcome(case, raw):
    key, phase, change = case
    rows = [s.split() for s in raw.splitlines() if s.strip()]
    posts = [r for r in rows if r[0] == "POST"]
    code = dict(t="48", s="48", x="7", f="49", b="49", e="36")[key]
    if [r[2:] for r in posts] != [[code, "0"], [code, "1"]]:
        return "inconclusive"
    result = re.findall(r"^RESULT (\d+) (\d+) (\d+) (\d+) (\d+) \[(.*)\]$", raw, re.M)
    if len(result) != 1 or rows[-1] != ["EXIT", "0"]:
        return "inconclusive"
    times = {}
    focus = []
    for r in rows:
        if r[0] in ("START", "BEGIN", "SECOND"):
            times[r[0]] = float(r[1])
        if r[0] == "MARK":
            if r[2] == str(10 + int(change)):
                times["END"] = float(r[1])
            if 100 <= int(r[2]) <= 104:
                focus.append((float(r[1]), int(r[2]) - 100))
    if len(times) != 4:
        return "inconclusive"
    start, begin, end, second = [times[t] for t in ("START", "BEGIN", "END", "SECOND")]
    if abs(begin-start-1) > .1 or abs(second-begin-1) > .1:
        return "missed"
    low, high = {"b": (start, begin), "d": (begin, end), "a": (end, second)}[phase]
    post = float(posts[0][1])
    if not low < post <= float(posts[1][1]) < high:
        return "missed"
    prior = [f for t, f in focus if t < post]
    if not prior or prior[-1] != (2 if key in "be" else 1):
        return "no-focus"
    a, b, c, edits, replaced = map(int, result[0][:5])
    text = result[0][-1]
    if change == "3":
        return "redirected" if b or c else "old-action" if a else "silent"
    if change == "2" and replaced:
        return "redirected"
    if key in "be":
        if b or c or text or edits:
            return "unexpected"
        return "once" if a == 1 else "duplicate" if a else "silent"
    if a or b or c:
        return "unexpected-action"
    if key in "xf":
        value = classify("x" if key == "x" else " ", text, low, post, high)
        if value == "once" and edits != 1:
            return "callback-mismatch"
        return value
    if text or edits:
        return "unexpected-edit"
    steps = [f for t, f in focus if t >= post]
    if not steps:
        return "no-move"
    if change == "1" and len(steps) == 1 and steps[0] in (2, 3):
        return "old-chain" if steps == [2 if key == "t" else 3] else "new-chain"
    return "one-step" if steps == [2 if key == "t" else 3] else "other-move"


def delivery(raw):
    rows = [s.split() for s in raw.splitlines() if s.strip()]
    posts = [r for r in rows if r[0] == "POST"]
    events = [r for r in rows if r[0] == "EVENT"]
    if not events:
        return "unobserved"
    if len(events) != 2 or [r[2:] for r in events] != [r[2:] for r in posts]:
        return "mismatch"
    times = [float(r[1]) for r in posts + events]
    return "ordered" if times == sorted(times) else "mismatch"


def complete(trials, explicit_buttons=False):
    cases = {key + phase + "0" for key in "tsxfbe" for phase in "bda"}
    cases.update("td1 sd1 xd2 fd2 bd3 ed3 xd4 fd4 ta1 sa1".split())
    if explicit_buttons:
        return set(trials) == {"rune-" + case for case in cases if case[0] in "tse" or case == "bd3"}
    return set(trials) == {name + "-" + case for case in cases for name in ("blood", "gpui", "rune")}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("path", type=Path)
    parser.add_argument("--save", type=Path)
    parser.add_argument("--explicit-buttons", action="store_true")
    args = parser.parse_args()
    path = args.path
    if path.is_dir():
        trials = {p.stem: p.read_text() for p in sorted(path.glob("*.txt"))}
        if args.save:
            args.save.write_text(json.dumps(trials, indent=2) + "\n")
    else:
        trials = json.loads(path.read_text())
    valid = complete(trials, args.explicit_buttons)
    for label, raw in trials.items():
        name, case = label.split("-")
        verdict = outcome(case, raw)
        valid &= verdict not in ("missed", "inconclusive", "no-focus")
        print(name, case, verdict, delivery(raw))
    if not valid:
        sys.exit("Incomplete comparison. Inspect the individual trial outcomes.")
