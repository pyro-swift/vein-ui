# Mac desktop resource gate · #20

**Passed for this executable.** The [source commit and tree](git.txt)
and [toolchain](pin.txt) identify the input at 492b7a5. Reproduce on an
active Apple Silicon desktop with the qualified native Blood 0.0.22 pin.

```sh
scripts/run-mac-onscreen-gates.sh "$pin" --soak22
python3 -B evidence/desktop-short-20/mac/492b7a5/verify.py
```

The first command rebuilds, runs the short gate and starts the full phase
only after success. The second checks the archived data offline. The
[source](sources.sha256), [staged](staged.sha256) and [executable](binary.sha256)
digests passed both preflight and final checks. The long phase used the
same binary and ran uninterrupted. Earlier partial runs are excluded.

[Short telemetry](short.json) contains 10 cold starts, 20 input trials
and all 60 pipelined intervals. Recomputed nearest-rank p95 values were
322.062, 28.654 and 16.672 ms respectively. Synchronous ping-pong at
25 ms missed target. The existing gate accepts the pipelined path.
Idle CPU was 0.214% and live single-core CPU was 2.039%. All 100 window
cycles passed. Short peak RSS was 99.59 MiB.

[Full telemetry](full.json.gz) retains all 11,355 native batches and
parent arrival markers in a single gzip file. Native time was
7200.147913 s and the external marker span was 7200.166994584 s.
The longest gap was 0.713 s. Across 227,098 frames and 2,272 GPU
uploads, every batch met the active lease and reclamation checks.
Teardown reported zero leaked leases and zero leaked GPU textures.
Peak RSS was 92.95 MiB and average process CPU was 4.682% of one core.

The full phase alternates up to 20 synchronous frames with eight idle
polls. Its measured p95 interval of 100 ms includes those idle periods.
It provides no continuous 60 Hz claim. This test does not qualify
VoiceOver, physical input, device recovery, rollback or another platform.
