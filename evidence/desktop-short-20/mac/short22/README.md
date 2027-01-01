# Mac desktop short run after input and resource changes

Run `scripts/run-mac-onscreen-gates.sh "$pin22" --short22` on an active
Apple Silicon desktop. [Telemetry](telemetry.json) covers the binary in
[binary.sha256](binary.sha256) with the [frozen engine](engine.txt).
The source and staged manifests were checked after the run. The host
and fixture differ from the [historical two-hour run](../492b7a5/README.md).
The cross-platform fields in this capture were constants in the Mac runner.
This run measured Mac only.

All 10 cold starts and 20 input trials passed. Cold p95 was 234.35 ms
and input-to-visible p95 was 33.90 ms. Pipelined p95 was 16.667 ms
across 60 intervals. Synchronous p95 was 25.00 ms and missed target.
Idle CPU measured 0.281% of one core with zero encodes or submissions.
Live CPU measured 4.166%. All 100 window cycles passed. Peak process
RSS was 99.08 MiB. The 15.160 s soak completed 478 frames and reported
zero leaked leases and GPU textures. This binary has no two-hour result.
