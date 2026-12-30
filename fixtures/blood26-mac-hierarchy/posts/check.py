"""Replay the public AppKit snapshots and pre-post arguments, without a window."""
import sys
from collections import Counter
from pathlib import Path

# Observer letters identify retained objects, independent of labels and position.
# A is the branch. B and C are the equally named children. D replaces C. E
# and F are fresh after expansion. G is entirely outside the list viewport.
#         rows     focus     selected flags   disclosed    sort
states = [
    ("ABC",  "warmup", "B",  "A",  1),
    ("ABC",  "B",      "B",  "A",  1),
    ("ABC",  "B",      "C",  "A",  1),
    ("ABC",  "C",      "C",  "A",  1),
    ("ABC",  "C",      "C",  "A",  2),
    ("ACB",  "C",      "C",  "A",  2),
    ("ACB",  "C",      "C",  "A",  2),
    ("AB",   "group",  "",   "A",  2),
    ("ABD",  "D",      "D",  "A",  2),
    ("A",    "group",  "",   "",   2),
    ("AEF",  "F",      "F",  "A",  2),
    ("AEFG", "group",  "F",  "A",  2),
    ("AEFG", "group",  "FG", "AG", 2),
    ("AEFG", "group",  "FG", "AG", 2),
    ("AEFG", "group",  "F",  "",   0),
    ("AEFG", "group",  "E",  "",   0),
    ("AEFG", "header", "E",  "",   0),
    ("AEF",  "header", "E",  "A",  0),
    ("AEF",  "header", "E",  "A",  0),
    ("HIJ",  "header", "",   "",   0),
    ("HIJ",  "header", "I",  "",   0),
]


def expected(step, profile):
    rows, focus, flags, opened, sort = states[step]
    if profile == "stock" and 1 <= step <= 15:
        focus = "group"
    outline = profile != "stock" and (sort or step >= 17)
    fixed = profile == "posts"
    if step >= 19 and not fixed:
        rows += "E"
        flags += "E"
    visible = (rows[:3] if fixed else rows) if outline else ""
    state = dict(list="AXOutline" if outline else "AXList", count="99998" if step == 9 else "100000",
                 rows=rows, visible=visible, focus=focus, flags=flags, disclosed=opened if outline else "",
                 selected=(flags.rstrip("G") if fixed else flags) if outline else "",
                 sort=str(sort if outline else 0))
    posts = []
    if step in ((1, 16) if profile == "stock" else (1, 3, 7, 8, 9, 10, 11, 16)):
        role = {"group": "AXGroup", "header": "AXButton"}.get(focus, "AXRow")
        posts.append(("AXFocusedUIElementChanged", focus, role, ""))
    if step in (5, 7, 8, 9, 10, 11, 17, 19):
        posts.append(("AXLayoutChanged", "view", "AXUnknown", "list" if fixed and step != 17 else ""))
    if fixed:
        if step in (2, 7, 8, 9, 10, 19, 20):
            posts.append(("AXSelectedRowsChanged", "list", "AXOutline", ""))
        if step in (9, 10):
            posts.append(("AXRowCountChanged", "list", "AXOutline", ""))
            posts.append(("AXRowCollapsed" if step == 9 else "AXRowExpanded", "A", "AXRow", ""))
        if step in (4, 14):
            posts.append(("AXLayoutChanged", "view", "AXUnknown", "header"))
    return state, sorted(posts)


def check(path, profile, traced):
    step = last = rev = ns = serial = 0
    read = False
    lifetime = None
    events, retired = [], []
    counts = Counter()
    targets = set()
    for line in path.read_text().splitlines():
        if not line.strip():
            continue
        kind, *parts = line.split()
        if kind not in ("VEIN_FRAME", "Read", "Post", "Route", "Retired"):
            continue
        data = dict(item.split("=", 1) for item in parts)
        if kind == "VEIN_FRAME":
            assert not events and not read, ("receipt changed before Route", step, line)
            assert profile != "stock" and data["backend"] == "metal" and data["source"] == "presentedTime"
            current = tuple(data[key] for key in ("window", "device", "layer", "backing"))
            if lifetime is None:
                lifetime = current
            assert current == lifetime and float(data["backing"]) > 0, line
            assert int(data["rev"]) > rev and int(data["presented_ns"]) > ns and int(data["serial"]) > serial
            rev, ns, serial = (int(data[key]) for key in ("rev", "presented_ns", "serial"))
            continue
        assert int(data.pop("step")) == step, line
        if kind == "Retired":
            assert data == dict(id="E" if step >= 19 else "C", enabled="0", press="0"), line
            retired.append(step)
            continue
        state, posts = expected(step, profile)
        if kind == "Route":
            assert read and int(data["rev"]) > last, line
            last = int(data["rev"])
            assert profile == "stock" or last == rev, line
            assert int(data["keys"]) == (step >= 3) and int(data["presses"]) == (step >= 6), line
            want = posts if traced else []
            assert sorted(events) == want, (path.name, step, events, want)
            events.clear()
            read = False
            step += 1
            continue
        assert not read and (profile == "stock" or rev > last), line
        if kind == "Post":
            name, target, role, hints = (data.pop(k) for k in ("name", "to", "role", "hints"))
            events.append((name, target, role, hints))
            counts[name] += 1
            targets.add(target)
        else:
            read = True
        assert data == state, (line, state)
    assert step == len(states) and retired == ([7, 8, 19, 20] if profile == "posts" else [7, 8])
    if traced:
        print(path.name, "targets", sorted(targets), "posts", sum(counts.values()), dict(counts))
    else:
        print(path.name, "query and action control passed, posting recorder omitted")


if __name__ == "__main__":
    if not __debug__:
        sys.exit("Run without Python optimization to enable checks")
    for mode in ("stock", "active", "posts"):
        for trace in (False, True):
            check(Path(sys.argv[1]) / (mode + (".log" if trace else "-plain.log")), mode, trace)
