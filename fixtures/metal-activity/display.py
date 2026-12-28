"""Filter CPU-ranked samples by positive CAMetalDrawable presentation time."""
import csv
from pathlib import Path
from statistics import median
import sys

root = Path(sys.argv[1])
seen = {}
for line in (root/'native.log').read_text().splitlines():
    if line.startswith('display '):
        _, mode, rep, scenario, tick, latency = line.split()
        if scenario == '-1' and float(latency) > 0:
            seen[mode, rep, tick] = float(latency)
with (root/'results.csv').open() as f:
    samples = list(csv.DictReader(f))
print("mode displayed/total gpu_us done_us display_us")
for mode in 'ABCD':
    group = [r for r in samples if r['cells']=='-1' and r['mode']==mode]
    valid = [r for r in group if (mode,r['rep'],r['tick']) in seen]
    print(mode, f'{len(valid)}/{len(group)}', end=' ')
    if not valid:
        print('unavailable')
        continue
    print(*(round(median(float(r[key]) for r in valid),2) for key in ['gpu_us','done_us']),
          round(median(seen[mode,r['rep'],r['tick']] for r in valid),2))
