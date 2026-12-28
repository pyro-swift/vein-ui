"""Report paired run medians, never promote an experiment automatically."""
from pathlib import Path
from statistics import median
import sys

rows = {}
for line in Path(sys.argv[1]).read_text().splitlines():
    if not line.startswith("cells="):
        continue
    row = {k: int(v) for k, v in (pair.split("=") for pair in line.split())}
    rows.setdefault((row["cells"], row["clip"]), []).append(row)

summary = {}
for cells in (0, 1, 48):
    for mode in (0, 1):
        runs = rows[cells, mode]
        if len(runs) != 3:
            raise ValueError("expected 3 repetitions per case")
        result = {key: median(r[key] for r in runs) for key in runs[0]}
        summary[cells, mode] = result
        print(" ".join(f"{k}={v}" for k, v in result.items()))

full = summary[1, 0]
clip = summary[1, 1]
ratio = full["work_us"] / clip["work_us"]
print(f"Sparse submission speedup {ratio:.3f}x")
if ratio < 2 or clip["p95_us"] > full["p95_us"] or clip["footprint"] > full["footprint"]:
    print("NO-GO")
else:
    print("Review correctness and native lifetime evidence before adoption")
