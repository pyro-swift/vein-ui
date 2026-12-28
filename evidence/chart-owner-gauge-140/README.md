# Retained chart owner baseline

`scripts/spatial-paint.sh <Blood-v0.0.22-pin> --chart-gauge-only`

The old 60-slot history fixture proved the stroke payload, not the capacity
of the retained scene or encoder. Reuse its exact gaps, extrema, geometry
and label. In the isolated build, `Tree.chart_gauge` observes the Tree's
model and public Blood vector fields; the fixture's Backend runs the existing
`encode_gpu` once per submitted frame. No additional renderer or shipped API.

The [numeric report](summary.jsonl) pins fixture source
`82e1bf549cf93a89239a3b0cd7f29dae7786e30c`, the gate source manifest and
executable hashes. Blood v0.0.22, Mac arm64; logical viewport 140 × 80 at
nominal 1×. No native window, pacing, scanout or GPU submission. All five
existing polyline tests and both new chart-gauge tests ran and passed; the
observer rejects a foreign encoder owner and does not grant displayed authority.

| Selected owner vectors | Used bytes | Reserved element capacity, bytes |
|---|---:|---:|
| Model node and Canvas vectors | 5,112 | 9,656 |
| Current declaration | 7,169 | 46,884 |
| Draft declaration | 456 | 46,884 |
| Shown | 6,289 | 77,676 |
| Previous shown | 0 | 77,676 |
| Layout | 165 | 2,368 |
| Projected | 164 | 13,276 |
| Encoded CPU frame | 3,584 | 979,520 |
| Stroke subset of encoded | 3,456 | 131,072 |
| Text subset of declaration | 107 | 3,328 |
| Text subset of encoded | 64 | 176,640 |

At live, all three enabled trials agreed. Each size comes from
`Vec.len()` or `Vec.cap()` times the actual element ABI size, not estimated
reserve floors or allocator RSS. The subset rows overlap and must not be
summed. Some descriptors reference external storage; strings, private
maps, text shaping objects, allocator rounding, other unobserved scene
fields and native allocations are not covered. The Mac native renderer
[probe](../resource-gauges-mac-140/README.md) measures other owners on its
own workload, not this chart's physical bytes.

Live performed a build, layout, probe and paint. Idle and hidden performed
none; they intentionally retained the selected buffers. Restore painted
once and populated the previous buffer, while capacity stayed the same.
Close consumes the Tree and the encoder leaves scope; it records the ended
owner, not a guessed post-release zero or an OS memory-return receipt.

Three alternating off/on pairs, 1,000 fresh synthetic lifecycle cycles per
trial: median elapsed 20.000 ms off, 20.436 ms on. Median child CPU
23.001 ms off, 23.486 ms on. All six trials recorded identical cumulative
heap allocations (280,000) and requested heap bytes (1,700,240,000).
Those totals describe churn over 1,000 cycles, not concurrent memory.
Each measured snapshot had zero additional heap allocations. The reducer
rejects missing phases, foreign owners and impossible capacities. Timings
are diagnostic, not a sustained 1 Hz or application-performance budget.
