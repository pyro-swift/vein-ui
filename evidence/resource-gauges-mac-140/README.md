# Mac owner sizes, not Metal residency

[Current commands and Metal completion counts](flights22/README.md) use separate portable and native pins.

The historical run below used `scripts/resource-gauges.sh <Blood-v0.0.22-pin> --confirm-owned-window`.
This run used Vein `031f404173909b586ce5aebad60045476b34cc57`, Blood source
`0d07ddcf89721ce27cff19f8a346029fc0f28937`, macOS 26.5.2 arm64, Apple clang 21.
Portable tests: 10/10 freshly executed; six portable trials, no additional observer heap allocations.

| SHA-256 | Artifact |
| --- | --- |
| 73fb1ae769cfce4332fab7e6931e3d2f00f3309e395acc4c6e79ce46de0d941e | Native fixture executable |
| 824b30d9a01aef5811cda792f38d3c4f0b70511b1e6e27b0d3670d8aa7078e88 | Temporary Metal translation unit, with pre-free witness |
| 07f1f5fc8993201a5caa12028d704b25c051bbab6d70be7aa048582af7d2ceba | Gate source manifest |

[Raw fixture output](owned-fixture.txt) contains six Metal runs and one CPU window's five phases.
All process counters belong to the synthetic fixture itself.

### Headless Metal, 1920 × 1360 pixels at 2×

All three enabled runs measured the same owner sizes at the checkpoint after 12 unpaced frames.
Atlas texture: 4,325,376 B mono, no color or icon texture. Staging: 786,432 B.
Target: 10,944,512 B. Uploaded image: 32,768 B. Instance buffers: 399,360 B.
Text layout retained 6,144 B of label-key capacity and 192 CoreText references;
the objects' private heap sizes are unknown. The image slots cleared on explicit
release. All tracked owner slots cleared on renderer destruction. Neither
observation establishes when a GPU driver returns physical pages.

On base `902d052d`, the same atlas, target and upload under this workload
reported 8,388,608 B, 10,444,800 B and 16,384 B from formulas. That fixture passed.
The revised fixture queries actual Metal allocations. Disabled rows skip the
observer: zero owner fields in those rows are not measurements.

The six executions ran off/on, on/off, off/on. Median elapsed time:
16.664 ms off and 18.063 ms on (1.084×). Median process CPU time:
12.584 ms off and 13.661 ms on. These timings include renderer creation,
12 frames and teardown. Three alternating pairs give a diagnostic comparison,
not a production CPU percentage or a frame-time budget.

### One owned CPU window

Phase codes 0–4 are live, idle, hidden, restored and closed. Owner 1 is local
to this fixture. Context and image each reported 10,444,800 B spans at live,
idle and restored. They may alias; do not sum them. Hidden retired the first
acquisition; restore acquired the second. Closing hid the window, captured
the balanced 2/2 native counters, disposed the handle, and confirmed it
refused subsequent observation. Idle is one poll without painting, not a
timed idle interval. OS RSS and physical footprint are separate counters,
not sums of tracked allocations. No drawable queue size, physical display,
GPU residency or product measurements are asserted.
