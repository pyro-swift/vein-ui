# Mac hide and restore input (#141)

Run `scripts/run-mac-onscreen-gates.sh <0.0.22-pin> --rest-routes22`.
The script stages engine d9ca396 with the scheduler from a3fc3f4.
The [staged sources and executable](routes.sha256) include test-only traps
at the read and write entries to the native clipboard. Neither fired.
The test sends synthetic copy, cut and paste shortcuts to the session.
It does not send system keys or read or change clipboard contents.

In the [two-window trial](routes.txt), hiding cancelled marked text and
reclaimed four transient resources. Hidden and awaiting-confirmation
states rejected pointer input, IME edits and shortcuts. Once restored,
focus, value, list selection and scroll matched their original values.
The old stamp could no longer commit. A fresh stamp provided a current
cursor and accepted an edit. Six desktop fixture tests passed.

The first build refused an untyped shortcut list. Explicit i32 values
fixed compilation. A macOS input-method wake-up warning was observed
during the successful trial. Physical IME behavior remains open.
The observed 123.6 ms includes the harness warmup. One trial cannot
qualify latency or savings. No idle threshold or polling default changed.

## Paired follow-up

The same serial command now rotates two wait policies over six launches.
Replay the [record](paired.txt) with
`python3 fixtures/desktop-gate/check_restore_timing.py evidence/mac-rest-141/paired.txt`.
[Hashes](paired.sha256) cover the staged scheduler, host, fixture, shell
with clipboard traps and executable. The input-method warning recurred.

| Wait policy | Median restore | Maximum restore | Within 100 ms |
| --- | ---: | ---: | ---: |
| Existing | 113.911 ms | 121.979 ms | 0/3 |
| Short | 81.979 ms | 99.943 ms | 3/3 |

All six first submissions dropped. Each retry received confirmation.
The short arm drains without waiting before the initial submission.
After a settled drop it polls twice for up to 10 ms each and drains
again without a timed wait. A pending submission never qualifies as a
drop. Each run preserved state and refused stale input through recovery.
The reported total includes all failed attempts and ends at observed
confirmation. Retry wait is part of earlier attempts.

Keep the short policy in the fixture. The worst result leaves under
0.06 ms of headroom. These zero-dwell trials do not establish memory
savings, deadline handling or the safety of longer idle polling.
Full trim comparisons require at least three matched pairs with both
5% and 1 MiB savings in every pair, observed reclamation and a maximum
restore of 100 ms. A candidate still needs separate release qualification.

## Visibility with a pending image

Both visibility calls return `InFlightBusy` before touching the window,
IME cursor, residency clock or pool if the bridge observes an unsettled
submission, receipt or GPU fence. Pump events, settle through the bridge
and retry the desired visibility once the owner is idle. Recovery and
teardown remain separate.

The [old behavior](visibility/before.txt) failed the new replacement check
at code 38. Run the serial launcher with `--receipts22` for the
[replacement and teardown](visibility/native_run.txt) on the resource
fixture with its capacity backport. The [six routing trials](visibility/routes.txt)
use the scheduler overlay with clipboard traps. All retained the field
state. The existing wait reached 128.952 ms and the short arm reached
91.251 ms. This change leaves waiting and trimming defaults intact.
