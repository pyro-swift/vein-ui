# #212 decision — NO-GO for copied, clipped CPU frames

Keep full rendering for changed content. On this macOS 26.5.2 arm64 host,
sparse renderer work took 47% longer with clipping. The speedup was 0.682×
against a 2× target, and the median trial p95 increased by 676 µs.
No consumer or renderer patch enables the experiment.

Run `scripts/run-mac-onscreen-gates.sh <blood25-pin> --cpu-damage` with
the same [isolated pin as #211](../mac-cpu-noop/README.md). Recalculate the
[recorded trials](damage.txt) with
`python3 fixtures/mac-cpu-damage/summarize.py evidence/mac-cpu-damage/damage.txt`.

## Matched native window

One standard 960×680 pt window (1920×1360 px), 48 fixed text cells,
30 ticks at 40 ms per tick per case, three repetitions alternating order.
Each pair uses the same existing CoreGraphics painter, fresh context,
immutable CGImage and synchronous CALayer install. Static trials pump
events with no submissions, modeling the post-#211 idle cost. The actual
ordinary Runner suppression check is in #211. Sparse changes one cell,
dense changes all 48. Timing includes damage computation through return
from native submission. WindowServer and asynchronous compositor work
are unmeasured. CPU is the process user plus system time over the entire
trial. RSS and physical footprint are end samples.

Medians of the three trials, with work and CPU summed over 30 ticks.

| Cells | Path | Work ms | p95 µs | CPU ms | RSS bytes | Footprint bytes |
|---:|---|---:|---:|---:|---:|---:|
| 0 | Full | 0.006 | 1 | 1.065 | 121290752 | 57131992 |
| 0 | Clip | 0.003 | 1 | 1.042 | 121290752 | 57131992 |
| 1 | Full | 29.931 | 1149 | 14.243 | 121274368 | 57115608 |
| 1 | Clip | 43.891 | 1825 | 14.482 | 121274368 | 57115608 |
| 48 | Full | 29.111 | 1156 | 14.065 | 121274368 | 57115608 |
| 48 | Clip | 47.316 | 2031 | 14.443 | 121274368 | 57115608 |

Both changed paths made 30 raster calls, allocated 313,344,000 context
bytes and installed 30 complete images per trial. Sparse clipping reduced
explicit clear coverage from 313,344,000 to 2,970,240 bytes, but added
313,344,000 bytes of explicit copying. Dense clipping cleared 227,137,920
bytes plus the same copy. These are destination coverage counts. Actual
CoreGraphics write traffic, internal image copies and compositor uploads
remain unknown.

## Correctness and limits

At each of 1×, 1.25× and 2× the offscreen gate byte-compared all 60
benchmark transitions plus seven edge frames against full rendering.
201/201 matched. Only known stable plain text slots are eligible. Damage
unions old and new clipped bounds with a two-device-pixel margin and
outward rounding. Replay preserves paint order for intersecting text.
The test covers overlap, removal, reappearance, movement, resize and font
change. Movement, font or backing changes force full rendering. Quads,
strokes, indexed clips, effects and arbitrary reorder are outside this
fixture. Its trial state is single-window and test-only.

The native read-only gate checks current painted frame and generation.
It never publishes input routes. Failed and stale interactive updates are
checked in #211. No display receipt, application-level speedup or production
damage path is claimed.
