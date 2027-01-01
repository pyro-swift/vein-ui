"""Replay #321. Require complete traces even when the comparison is unsupported."""
import json
import math
from pathlib import Path
import sys

WIDTHS = (331.75, 332, 332.25, 331.75)
FLEX = ("wrap", "padded", "flex", "nowrap")
COMMON = FLEX + ("tracks", "auto")
EPS = 0.001


def require(value, context):
    if not value:
        raise ValueError(context)


def trace(path, cases):
    rows = {}
    for line in path.read_text().splitlines():
        case, step, boxes = json.loads(line)
        key = case, step
        require(key not in rows, key)
        require(len(boxes) == (3 if case == "flex" else 5), key)
        for box in boxes:
            require(len(box) == 4 and all(map(math.isfinite, box)), key)
        rows[key] = boxes
    require(set(rows) == {(c, s) for c in cases for s in range(4)}, path)
    for case in cases:
        require(rows[case, 0] == rows[case, 3], case)
    return rows


def check_oracle(rows):
    for case in COMMON:
        for step, width in enumerate(WIDTHS):
            row, *kids = rows[case, step]
            require(row[2] == width + (18 if case == "padded" else 0), (case, step))
            if case == "flex":
                size = (163.875, 164, 164.125, 163.875)[step]
                require(kids == [[0, 0, size, 20], [size + 4, 0, size, 20]], step)
                continue
            second = case == "tracks" or (case != "nowrap" and step in (0, 3))
            require([b[1] for b in kids] == [0, 0, 0, 24 if second else 0], (case, step))
            require(all(b[2:] == [80, 20] for b in kids), case)
            if case != "auto":
                start = 7 if case == "padded" else 0
                require([b[0]-start for b in kids] == [0, 84, 168, 0 if second else 252], case)
    require(rows["extra", 1][1:4] == rows["wrap", 1][1:4], "changed earlier items")
    require(rows["extra", 1][-1][1] == 24, "extra gap did not wrap")
    require(rows["stale", 0] == rows["wrap", 1], "stale allocation")


def observe(boxes):
    lines = sorted({b[1] for b in boxes[1:]})
    edges = [[math.ceil(2*p - .5) for p in (x, y, x+w, y+h)] for x, y, w, h in boxes]
    return [lines.index(b[1]) for b in boxes[1:]], edges


def difference(expected, actual):
    for i, (a, b) in enumerate(zip(expected, actual)):
        for axis, left, right in zip("xywh", a, b):
            if abs(left-right) > EPS:
                return f"{'RABCD'[i]}.{axis} {left} -> {right}"
    if observe(expected) != observe(actual):
        return "line or edge"


def main(folder):
    oracle = trace(folder/"taffy.jsonl", COMMON + ("extra", "stale"))
    check_oracle(oracle)
    for case, step in (("stale", 0), ("extra", 1)):
        why = difference(oracle["wrap", step], oracle[case, step])
        require(why, case)
        print(case, "rejected", why)
    for lane, cases in (("taffy", COMMON + ("extra", "stale")), ("rune", COMMON),
                        ("gpui", FLEX), ("blood", ("nowrap","three_or_four","flex","inset_tracks","tracks"))):
        rows = trace(folder/f"{lane}.jsonl", cases)
        for (case, step), boxes in rows.items():
            ref = {"three_or_four":"wrap","inset_tracks":"padded"}.get(case, case)
            delta = difference(oracle[ref, step], boxes)
            lines, edges = observe(boxes)
            print(lane, case, step, delta or "equal", "lines", lines, "edges2x", edges)
            if lane == "gpui":
                # Public prepaint bounds expose the already-snapped allocation.
                expected = [b[:] for b in oracle[ref, step]]
                expected[0][2] -= (0.25, 0, 0.25, 0.25)[step]
                if case == "flex":
                    expected[1:] = ([[0, 0, 163.5, 20], [167.5, 0, 164, 20]]
                                    if step in (0, 3) else oracle["flex", 1][1:])
                require(boxes == expected, (lane, case, step, boxes))
            else:
                require(not delta, (lane, case, step, delta))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
