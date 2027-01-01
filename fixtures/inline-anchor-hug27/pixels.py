"""Check native green action fill coverage against the clipped logical box."""
import re
import sys
from pathlib import Path
from PIL import Image

stage = Path(sys.argv[1])
log = Path(sys.argv[2]).read_text()
full = re.search(r"full action=([\d.,]+)", log)
cap = re.search(r"cap panel=([\d.,]+) done=([\d.,]+) semantic=([\d.]+)", log)
assert full and cap, "missing measured paint bounds"


def rows(path, action):
    x, y, w, h = action
    image = Image.open(path).convert("RGB")
    a, b = max(0, int(x + 6)), min(image.width, int(x + w - 6))
    result = []
    for yy in range(max(0, int(y) - 1), min(image.height, int(y + h) + 2)):
        count = sum(g > 150 and g > r * 1.5 and g > blue * 1.5
                    for r, g, blue in (image.getpixel((xx, yy)) for xx in range(a, b)))
        if count > (b-a)/2:
            result.append(yy)
    return result


action = [float(n) for n in full[1].split(",")]
clipped = [float(n) for n in cap[2].split(",")]
panel = [float(n) for n in cap[1].split(",")]
visible = float(cap[3])
whole = rows(stage / "inline-full.png", action)
part = rows(stage / "inline-cap.png", clipped)
assert whole and part, "action fill missing"
assert abs(len(whole) - action[3]) <= 2
assert abs(len(part) - visible) <= 2
assert len(part) < len(whole)
assert max(part) < panel[1] + panel[3] + 1
print(f"action fill rows full={len(whole)} clipped={len(part)} semantic={visible}")
