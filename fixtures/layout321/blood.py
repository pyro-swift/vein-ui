"""Group public Scene observations, preserving declaration order."""
import sys
import json

cases = ["nowrap", "three_or_four", "flex", "inset_tracks", "tracks"]
rows = {}
for line in sys.stdin:
    sys.stderr.write(line)
    if line.startswith("BOX321 "):
        _, case, step, key, *box = line.split()
        row = rows.setdefault((cases[int(case)], int(step)), [])
        if key != ["row", "a", "b", "c", "d"][len(row)]:
            raise ValueError(line)
        row.append(list(map(float, box)))
for (case, step), boxes in rows.items():
    print(json.dumps([case, step, boxes]))
