"""Check the ordinary owned-window receipt, including its resize epoch."""
import math
import re
import sys
from pathlib import Path

lines = [line for line in Path(sys.argv[1]).read_text().splitlines() if "VEIN_FRAME" in line]
pattern = (r"VEIN_FRAME backend=metal source=presentedTime window=(\d+) device=(\d+) layer=(\d+) "
           r"rev=(\d+) serial=(\d+) presented_ns=(\d+) backing=(\S+)")
seen = []
for line in lines:
    match = re.fullmatch(pattern, line.strip())
    if not match:
        sys.exit("malformed accepted frame")
    *numbers, scale = match.groups()
    row = tuple(map(int, numbers))
    if min(row) <= 0 or not math.isfinite(float(scale)) or float(scale) <= 0:
        sys.exit("missing frame identity, timestamp or backing scale")
    if seen and (row[:2] != seen[-1][:2] or row[2] < seen[-1][2] or
                 any(a <= b for a, b in zip(row[3:], seen[-1][3:]))):
        sys.exit("owner changed or frame identity regressed")
    seen.append(row)
if len({row[2] for row in seen}) < 2:
    sys.exit("no accepted frame on both sides of resize")
