# Fixed telemetry decision for #145

**Keep the existing commit path.** Across ten pairs the median ratio
of latest-value CPU to direct CPU was 0.998 on 7619a19 with the linked fixture. Both performed 7,200 builds,
layouts and probes each, with 359,880 strokes, 262,560 allocations and
354,684,480 cumulative allocated bytes per child. A small timing change
with no reduction in measured work does not justify a new engine API.

Run `scripts/telemetry26.sh <pin26>`. The [consumer](../../fixtures/telemetry26/main.blood)
advances through 60 logical seconds at one sample per second, replayed
120 times per measured child. Each fixed-size mono label and local CPU
polyline refers to the same sample. The 60-slot history has a fixed
0–100 domain and a missing sample every 13 seconds. A sequence number
fully determines this synthetic history. Production data would require
a coherent payload. No history or path cache is added to the engine.

The direct and single-slot cases alternate order. Each child runs one
warm-up history. Process CPU includes start and warm-up. In-process time
and heap deltas exclude warm-up. Receipt completion is synthetic. Tests
check semantic visibility, stale owner and epoch refusal, hidden/pending
coalescing, drops and recovery separately. Both paths commit every
distinct visible sample. The candidate only coalesces at the consumer
boundary. This experiment does not measure a new renderer, native
shaping cache misses, physical frame cadence, GPU residency, multi-core
grids or savings from a hypothetical paint-only primitive.
