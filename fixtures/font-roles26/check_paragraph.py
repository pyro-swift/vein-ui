"""Match the native paragraph trace to the Chromium reference by line."""
import json
import re
import sys
from pathlib import Path


def verify(reference, trace):
    version, *frames = Path(reference).read_text().splitlines()
    assert version and len(frames) == 12
    rows = iter(line for line in Path(trace).read_text().splitlines() if 'PARAGRAPH px=' in line)
    for density in (1, 2):
        for scale in (1, 1.25):
            first = None
            for width in (160, 48, 160):
                frame = json.loads(frames.pop(0))
                assert (frame['dpr'], frame['scale'], frame['width']) == (density, scale, width)
                assert frame['geometry']['text'] == 'Blue sky\nDay'
                assert len(frame['rows']) == (3 if width == 48 else 2)
                current = []
                for i, web in enumerate(frame['rows']):
                    row = {k: float(v) for k, v in re.findall(r'(\w+)=([.0-9]+)', next(rows))}
                    assert (row['px'], row['scale'], row['width'], row['line']) == (200*density, scale, width, i)
                    assert abs(row['baseline'] - web['base']) <= 1, (row, web)
                    for key in ('regular', 'bold'):
                        assert (row[key] > 0) == (web[key] > 0)
                    current.append(row)
                if width == 160:
                    if first is not None:
                        assert current == first, (first, current)
                    first = current
    assert next(rows, None) is None
    print(Path(trace).name, '12 frames, 28 matched lines')


if __name__ == '__main__':
    if len(sys.argv) < 3 or not __debug__:
        raise SystemExit('usage: python3 check_paragraph.py chrome.log native.log ...')
    for name in sys.argv[2:]:
        verify(sys.argv[1], name)
