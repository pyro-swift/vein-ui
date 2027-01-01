# X11 accessibility discovery after repeated failure (#143, #20)

The [previous run](../idle/README.md) reached 1.4982% on X11.
The new isolated retry test failed on 796a935 at the second pump.
After the change, the test counts two lookups through 1.1 seconds,
a third after the two-second backoff and a fourth 550 ms later when
a session address appears. Private bus disconnect, fresh announcement,
registry reattachment and 77 Blood tests passed. Reproduce with
`scripts/with-lavapipe.sh scripts/linux-ime-atspi.sh "$pin22" --headless22`.

Same [software profile and commands](../idle/README.md), new binary.
Use this directory for replay. First run overlapped the input build.
Each row covers 100 cycles per backend and a 15-second unpaced soak.

| Trial | Wayland idle ticks | X11 idle ticks | X11 CPU |
|---|---|---|---|
| t1 | 0 | 1 | 0.4996% |
| t2 | 0 | 0 | 0% |
| t3 | 0 | 0 | 0% |

All six reports met the unrounded 1% limit and recorded zero outstanding
leases and GPU resources. Zero ticks over two seconds leaves usage below
measurement resolution. Timing alone cannot isolate the effect of D-Bus
discovery. Retain the bounded change for the verified reduction in failed
lookups. A bus discovered only through X11 can take up to two seconds
plus the next pump to be retried after repeated failure.

Software results only. Physical presentation, two-hour endurance, live
IME and screen reader interaction remain unqualified.
