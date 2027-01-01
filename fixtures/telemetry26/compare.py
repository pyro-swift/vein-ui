"""Compare fixed output work. Each child has its own allocator and warm-up."""
import re
import resource
import statistics
import subprocess
import sys

fields = "frames strokes builds layouts probes ns bytes allocations".split()
print("pair", "mode", *fields, "cpu_us", sep="\t")
expected = None
ratios = []
for pair in range(10):
    times = {}
    order = ("direct", "latest")
    for mode in (order if pair % 2 == 0 else reversed(order)):
        before = resource.getrusage(resource.RUSAGE_CHILDREN)
        p = subprocess.run([sys.argv[1], mode], capture_output=True, text=True)
        after = resource.getrusage(resource.RUSAGE_CHILDREN)
        if p.returncode:
            raise SystemExit(p.stdout+p.stderr or "child failed")
        cpu = round(1e6*((after.ru_utime-before.ru_utime)+(after.ru_stime-before.ru_stime)))
        values = dict(re.findall(r"(\w+)=(\d+)", p.stderr))
        row = [int(values[key]) for key in fields]
        if expected is None:
            expected = row[:5]
        if expected != row[:5] or row[0] != 7200 or cpu <= 0 or not 49*7200 <= row[1] <= 51*7200:
            raise SystemExit("unmatched workload")
        times[mode] = cpu
        print(pair, mode, *row, cpu, sep="\t", flush=True)
    ratios.append(times["latest"]/times["direct"])
print("median paired CPU ratio", statistics.median(ratios), file=sys.stderr)
