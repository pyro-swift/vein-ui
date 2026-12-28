"""Summarize a serialized Metal replay. Timings in microseconds."""
import csv
from math import ceil
from pathlib import Path
from statistics import median
import sys

root = Path(sys.argv[1])
energy, display = {}, {}
for line in (root / 'native.log').read_text().splitlines():
    fields = line.split()
    if fields[:1] == ['energy']:
        _, mode, rep, scenario, nj, elapsed = fields
        energy[mode, int(scenario), int(rep)] = int(nj) / 1e6
    elif fields[:1] == ['display']:
        _, mode, rep, scenario, tick, latency = fields
        display[mode, int(scenario), int(rep), int(tick)] = float(latency)

with (root / 'results.csv').open() as f:
    rows = list(csv.DictReader(f))
assert len(rows) == 4 * 3 * 6 * 12
print('cells mode changed submit gpu done p95_done cpu rss_MiB footprint_MiB cache_MiB mJ displays median_display p95_display')
for scenario in [-1, 0, 1, 6, 32, 64]:
    for mode in 'ABCD':
        batch = [r for r in rows if r['mode'] == mode and int(r['cells']) == scenario]
        keys = [(mode, scenario, int(r['rep']), int(r['tick'])) for r in batch]
        assert len(set(keys)) == len(batch) == 36
        if not scenario:
            assert all(float(r['gpu_us']) == 0 for r in batch)
            continue
        assert all(float(r['gpu_us']) > 0 for r in batch)
        if scenario > 0:
            assert all(int(r['changed']) == scenario for r in batch)
        def mid(field):
            return median(float(r[field]) for r in batch)
        def p95(values):
            return sorted(values)[ceil(.95*len(values))-1] if values else -1
        visible = [display[k] for k in keys if display.get(k, -1)>0]
        results = [mid('changed'), mid('submit_us'), mid('gpu_us'), mid('done_us'),
                   p95([float(r['done_us']) for r in batch]), mid('cpu_us'),
                   *[mid(field)/2**20 for field in ['rss','footprint','cache']],
                   median(energy[mode,scenario,i] for i in range(3)),
                   len(visible), median(visible) if visible else -1, p95(visible)]
        print(scenario, mode, *(round(x,2) for x in results))
print("Static: 36/36 ticks skipped per mode")
