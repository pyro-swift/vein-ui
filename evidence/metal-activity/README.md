# Activity Metal replay

Run `scripts/run-mac-onscreen-gates.sh /path/to/pin --metal-activity`
on an otherwise idle Mac. The selector runs a standalone Objective-C/Metal
fixture and does not load the Blood pin or modify the engine. It opens one
owned window and writes a new temporary evidence directory. To recompute
the table from the recorded data run
`python3 fixtures/metal-activity/report.py evidence/metal-activity`.

## Workload

The historical [product probe](../m1-124-142/README.md) used 1 Hz sampling
and the matched renderer fixture used 960×680 pt at 2×. The local Aortask
desktop view at 5d75947 offers CPU, PID and memory sorting. This test
uses the CPU-sorted case. The [input](../../fixtures/metal-activity/trace.txt)
contains thirteen snapshots of the top sixteen local processes ranked by
the macOS ps CPU metric, with resident memory rounded down to MiB. The
capture script replaces PIDs with run-local integers and omits names.
Each frame has four columns, including synthetic names based on these IDs.
This is a controlled proxy. The ps CPU estimator, row grouping, text
shaping and scheduling differ from a packaged Aortask client.

One priming snapshot and twelve measured updates at 1 Hz per run.
Every transition moved 9–16 row identities. A separate 60 Hz sweep
changes 0, 1, 6, 32 or 64 of 64 cells in a deterministic dispersed
order, changing the numeric columns first. The actual fractions are
0%, 1.56%, 9.38%, 50% and 100%. These short bursts isolate sensitivity
to change density and do not simulate sustained scrolling.

## Paths

All four share an ASCII CoreText atlas, 20 fixed glyph slots per cell,
one alpha-blended instanced quad shader, BGRA8 targets and the same
1920×1360 drawable pool. Identical frames skip submission in all modes.
The three trials rotate the starting mode (ABCD, BCDA, CDAB).

* A rebuilds all instances and issues one direct draw.
* B updates changed cell instances in a shared buffer and executes a
  reusable indirect draw. It still creates a fresh render encoder per frame.
* C loads a persistent color texture, scissors the replay of opaque row
  backgrounds and glyphs to the union of changed cell rectangles and
  blits the whole texture to the drawable.
* D caches headers, row backgrounds, process names and IDs. A changed
  identity rebuilds that layer. Every submitted frame blits it to the
  drawable and loads that result for a separate numeric pass.

The offscreen gate checks B/C/D against A byte for byte before timing,
including the initial state and all 12 transitions in each of the six
scenarios. Unchanged frames retain the previous readback. GPU execution
is serialized to keep instance-buffer lifetime explicit. One in-flight
frame, fixed geometry, no resize, no OS input or accessibility claims.

## Measurement boundaries

Times are microseconds. Submit includes instance updates, drawable
acquisition and command encoding through commit. GPU time uses command
buffer timestamps. Done includes the synchronous completion wait. CPU
uses the process CPU clock through completion. Display latency is from
frame start to a positive drawable presented timestamp. Missing and zero
timestamps are excluded from latency and counted separately. RSS and
physical footprint sample the process after completion and include driver
allocations and pools shared across trials. Cache is Metal's allocation
size for the explicit persistent color texture only. It excludes the atlas,
indirect commands and other resources shared by all modes.

Energy is the median of three process ri_energy_nj deltas in mJ over a
whole scenario including waits. It cannot isolate GPU or system energy.
The device exposed GPUTimestamp only. C/D encode a 10,444,800-byte blit
per submitted frame (10.44 MB/s at 1 Hz or 626.69 MB/s at 60 Hz). A/B
encode no such blit. These are logical payloads. Actual DRAM bandwidth,
compression and WindowServer costs were not measured.

## Decision on Apple M5 Max, macOS 26.5.2

Use A with unchanged-frame suppression for this CPU-ranked workload.
The median change was 55.5 of 64 cells. Every update invalidated D's cached
identity columns. Retain D as a hypothesis for stable, dense numeric views
only. At fixed positions with 32 numeric changes, D reduced median GPU time
from 161 to 146 µs but completion time increased from 979 to 1053 µs.
C reduced one-cell GPU time from 160 to 148 µs but took 1221 µs through
completion versus 913 µs for A. Neither warrants a cache in this fixture.

Three runs × 12 updates per mode. Medians over all 36 submitted frames
except the last column, which uses only positive display timestamps.

| Mode | GPU µs | CPU µs | Completion µs | Footprint MiB | Valid displays | GPU µs, valid only |
|---|---:|---:|---:|---:|---:|---:|
| A | 166 | 584 | 1246 | 200 | 27 | 166 |
| B | 192 | 695 | 1328 | 200 | 18 | 191 |
| C | 274 | 855 | 1352 | 315 | 11 | 269 |
| D | 282 | 1239 | 1410 | 315 | 11 | 254 |

All 234 offscreen comparisons passed. See [summary](summary.txt),
[per-frame timings](results.csv) and [native callbacks](native.log).
A/B use no persistent color cache. C/D add 10.44 MiB each when active.
The larger observed footprint difference cannot be attributed solely to
this texture. The substantial variation in positive display counts limits
comparisons of latency, energy and CPU. Avoid extrapolating these short
measurements to product battery life or general engine performance.
This single-draw microbenchmark provides little command reuse opportunity
for B. It does not evaluate avoiding layout or text shaping in the Kit.

## Visibility cross-check

Run the same gate with `VEIN_DISPLAY_CHECK=1` to bring the owned window
forward before each mode and repeat only the ranked trace. All four runs
began visible and had 11/12 positive callbacks. The first measured tick
had no positive timestamp in each run. Recompute with
`python3 fixtures/metal-activity/display.py evidence/metal-activity/visible`.
On those frames A/B/C/D GPU medians were 160/197/267/256 µs. Display
latencies were 22.16/23.99/23.13/17.89 ms. D had the shortest latency in
this check, but that ordering did not hold across the main trials.
