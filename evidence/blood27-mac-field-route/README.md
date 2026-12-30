# E01 and native text admission on Blood 0.0.27

For the opt-in trial, see [the E01 replay and headless regressions at `59831c4`](59831c4/README.md) and [the earlier control and candidate at `6d705c2`](6d705c2/README.md). The results below describe the original profiles.

**FAIL, release gate open.** See [the decision and upstream contract](../../docs/mac-field-route27.md). On 2026-12-30 UTC, macOS 26.5.2 (25F84) arm64, Apple clang 21.0.0, the [official Blood release and profiles](../../docs/blood27.md) were unchanged. Kit locked Vein to `496ff9dba82ea412791a683422dfee25512816dc`. [Inputs](inputs.txt) record the staging scripts, lock, sources, profiles, producer and binaries. Both release and development binaries matched their respective earlier builds when rebuilt with [Kit 4a66c2f](https://github.com/pyro-swift/vein-ui-kit/tree/4a66c2f04766d3fc32ae5bf8d61ae774bd9456ae). The development build adds logging in a disposable copy.

## Offscreen

From this Vein checkout on an Apple Silicon Mac with Metal, set `pin` to the [verified local 0.0.27 archive and source](../../docs/blood27.md#reproduce-locally). Keep TMPDIR outside Git. Each invocation verified the pin and pristine VM 1/1 and native 48/48 tests first.

```sh
scripts/mac-field-route27.sh "$pin"             # exits 1 on the unresolved failures
scripts/mac-field-route27.sh "$pin" --baseline  # checks the exact recorded failures
scripts/mac-field-route26.sh "$pin26"           # historical control with the .26 pin
```

The historical replay passed 2/2 and reproduced both `Worke 0` and the unsafe `newr` replay. The 0.0.27 baseline requires the stock log and identical staged logs, including their failures.

The [client fixture](../../fixtures/blood27-mac-field-route/client.patch) uses a test-only headless command to call the stock NSTextInputClient methods on an unattached UiMetalView for this shell. The [consumer](../../fixtures/blood27-mac-field-route/edit_tests.blood) exercises Runner.next, the native inbox and UTF-8 FIFO, Scene, field callback history and model. The [receipt fixture](../../fixtures/blood27-mac-field-route/clock.patch) enables the existing gate on a headless Runner and substitutes controlled receipt identity, arm and poll results for a real presentation. Only the staged profiles use it. The [controlled tests](../../fixtures/blood27-mac-field-route/receipt-tests.inc) check a submission is outstanding. The fixture never enters a Kit stage.

| Offscreen test | [Stock](stock.log) | [Mac and Mac outline](staged.log) |
|---|---|---|
| Two `r` commits, marked text, a single `e` + U+0301 + 👩‍💻 commit, explicit empty preedit and fresh `!` without overlap | Pass | Pass |
| Clear, combined commit and resumed mark in one poll | Pass | Pass |
| Unmark an active candidate, then unmark again when idle | Missing acceptance | Missing acceptance |
| Replace UTF-16 range 0..1 in `old` with `r` | `oldr` | `oldr` |
| Queue `r`, redraw status, same callback destination | Pass | Lost |
| Same redraw with equal-value rebinding | Wrong recipient | Rejected |
| Hold status presentation while two `r` commits, mark and composed commit arrive | — | Zero edits on each held turn. Zero of three required edits on settlement before fresh `!`, which succeeds |
| Explicit empty preedit without insertion during a held presentation | — | Native clear, Scene still marked on settlement. Fresh `!` clears it |
| Unmark an active candidate during a held presentation | — | Scene still marked, no acceptance. Only fresh `!` reaches the model |
| Replacement, read-only editor, retirement, focus transfer, blur | — | Rejected |
| Failed arm | — | Rejected, fresh edit succeeds |
| Drop, device or layer change before polling the queued commit | — | Zero edits, then one fresh `!` |
| Same invalidations after a Runner turn with the receipt still held | — | Zero edits while held and on invalidation, then one fresh `!` |
| Test cases | 3/6 passed | 9/15 passed on each, identical logs |

The cancellation control uses an explicit empty marked update followed by no insertion. Unmark is an [independent acceptance case](../../docs/mac-field-route27.md#unmark-discard-and-resumed-composition). The intermediate commit check observes the callback value and final preedit state, without recording every system callback.

All failures are assertion failures. The control includes explicit FIFO emptiness checks. The synthetic host cannot certify native display timing, keyboard layout or a system input method. No saturation, aborted-turn, timeout or long-duration claim.

## Owned foreground replay

Use the same pin and an explicitly trusted local Kit checkout with the recorded lock in a dedicated interactive session that already has accessibility and event posting permissions. Run serially with no other input. The [runner](../../scripts/mac-field-live27.sh) builds ordinary and outline E01 with `packages/vein/verify.sh`, copies each workspace, applies the existing [trace](../blood26-mac-field-route/trace.patch) and builds `--dev`. No visibility, keyboard or receipt bypass is installed.

```sh
export VEIN_FIELD27_KIT=/absolute/path/to/vein-ui-kit
scripts/run-mac-onscreen-gates.sh "$pin" --field-route27
```

The [producer change](../../fixtures/blood27-mac-field-route/overlap.patch) applies only to a copy of the [historical Swift producer](../blood26-mac-field-route/replay.swift). It checks the child PID, window and search focus, then posts individual Unicode down/up pairs to that PID. It uses the 120 ms sequence and synchronizes the second `r` to the first observed arm after `REFRESH len=5`, with a two-period observation bound.

The [original pair](overlap-original.txt) recorded edit lengths. A new [development-only probe](../../fixtures/blood27-mac-field-route/prefix.patch) in the [Kit ab8b63d](https://github.com/pyro-swift/vein-ui-kit/tree/ab8b63dcddf5053381e3024231fd632a61173aa0) replay checks each callback against the known prefixes of `Worker 0` and `Worke 0`. It logs two booleans without exposing arbitrary input. Both release binaries matched the previous pair. The one-byte insert and FIFO records distinguish `r` from other bytes and rely on producer order for the remaining characters.

The [trace checker](../../fixtures/blood27-mac-field-route/check-overlap.py) requires insertion strictly between arm and presentation with no intervening submission. The sixth callback must follow display. Keys may arrive ahead of delivery. Each timestamped admission must have its own FIFO read for a commit and its own edit and query revision for a text change. The refused `r` in baseline mode must drain without editing. The checker also verifies the independent focused AXValue.

The gate returned 1 on the [two new traces](overlap.txt). A setup failure or an absent overlap is inconclusive. Both checks below run offline. The [CLI tests](../../fixtures/blood27-mac-field-route/test_overlap.py) include synthetic successful delivery and deliberately misordered traces. The offscreen script runs them as well.

```sh
python3 fixtures/blood27-mac-field-route/check-overlap.py evidence/blood27-mac-field-route/overlap.txt --baseline
python3 fixtures/blood27-mac-field-route/test_overlap.py
```

The [separate sweep](paired.txt) used the unchanged historical producer against uninstrumented release directories, outline first. An initial attempt stopped during ordinary focus setup. A fresh 12-child sweep completed with two mismatches per profile. Three values were redacted by the producer. These reads establish neither overlap nor the first failing stage. The development sweep also stopped at outline window setup after six ordinary children. The subsequent synchronized pairs used fresh children. Keep these observations separate. No failure rate, physical typing, speech or display scanout is inferred.
