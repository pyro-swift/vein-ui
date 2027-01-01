# Linux idle regression, #20 and #143

**X11 fails repeatability.** Keep the 1% ceiling. All six lanes completed
100 window cycles with zero outstanding leases and GPU resources. Peak RSS
stayed below 372 MiB. Each lane then exercised a short workload with local
submission timing. No compositor timing, physical GPU or two-hour qualification.

| Run | Wayland idle ticks / CPU | X11 idle ticks / CPU | Wayland / X11 soak frames |
|---|---|---|---|
| t1 | 0 / 0% | 1 / 0.4997% | 591 / 2293 |
| t2 | 1 / 0.4995% | 2 / 0.9991% | 591 / 2571 |
| t3 | 0 / 0% | 3 / 1.4982% (fail) | 591 / 2643 |

At 100 ticks/s over about two seconds one tick changes CPU by about
0.5 percentage points. Apply the threshold before rounding. The earlier
profile at 2fdedf1 (X11 1.99735%, Wayland 0%) used a different build.
These samples alone cannot attribute a change to the AT-SPI retry fix.

Run `scripts/with-lavapipe.sh scripts/linux-gate.sh "$pin22"` then repeat
the Python harness twice with the same binary and fresh output directories
(`--cycles 100 --soak-seconds 15 --lane both`). Ubuntu 26.04 linux/amd64
under OrbStack on arm64 macOS, offline, one Mesa worker and one malloc arena.
libwgpu_native.so SHA-256
`be0d8270dd9d78e1039eeb413ee21be8a89776a752e56d6b0f57eefbbc2d749c`.
From the repository root run
`python3 -B fixtures/linux-ime-atspi/replay_soak.py evidence/desktop-short-20/linux/idle/t3`
for each run. Replay checks transcript consistency and CPU arithmetic.
A consistent failing report still fails qualification.
