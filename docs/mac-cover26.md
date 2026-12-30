# Covered Metal windows on Blood 0.0.26

[Vein #282](https://github.com/pyro-swift/vein-ui/issues/282) asks whether useful sampling can continue without retrying an unpresentable scene and still expose the latest value. **No for production.** Deferring the covered step reduced 67 draw callbacks to two for two samples in the original measurement. In a [later run](../evidence/blood26-mac-cover/stale/trial-periodic.log#L44-L55), sample 11 had already arrived when Metal first presented 10. The host confirmed 10 and published it to accessibility. Keep the normal receipt stage and the ordinary 500 ms subscription unchanged.

## Cause on the pinned host

An ordered window can be [visible][visible] with no part [exposed][occluded]. Blood [tracks key, blur and close][delegate] and [declared visibility][kind]. Neither identifies full coverage. There is no window occlusion event in this pin's delegate. The [Mac receipt additions][mini] handle miniaturization. Neither the [identity nor arm check][arm] excludes an ordered, covered window. An ordinary [Runner timer dispatch][draw] asks for a draft on each sample even without any new user input.

The repeated draws originate in the **Vein receipt stage**. [Blur][blur] retires input state and invalidates. If that frame drops, [Metal reports a zero presented time][time]. The stage's [drawable handler][handler] reports a drop, [the Runner retires and invalidates again][retry], then [the pending wait][wait] caps sleep at 16 ms. Every retry can create another drop. A late completion from the initial transition can still have a positive presentation time. This is why the first 350 ms are measured separately. The controls distinguish [the 500 ms timeout][retry] from a settled rejection. The idle control rules out a dependence on the application's refresh subscription.

## Isolated experiment

Use Apple's [per-window transition][change] on the existing delegate. A notification carries no region, presentation, focus or application visibility authority. [Rune's Mac callback][rune] likewise checks live state on delivery. Its [rest deadlines][rest] address memory under sustained activity and at rest. This test leaves trimming to [#141](https://github.com/pyro-swift/vein-ui/issues/141).

The [probe](../patches/blood-v0.0.26-mac-cover-probe.patch) applies only inside the [experiment](../scripts/mac-cover26.sh) on a disposable archive. It checks the main thread, live handle, delegate, ordinary window, key state and current coverage before deferring dirty work. A pending receipt must settle first. Pending reveal, an already encoded submit, active display link and disarm keep their normal paths. The probe retains the draft, clears the input admission timestamp and suppresses the immediate step and active wait cap for that dirty slot. It leaves [other deadlines][timers] and the [hidden restore request](mac-restore26.md) alone. A sample still builds its normal draft. There is no second model, polling subscription, replayed event or new timer.

A single generation-bound request records the need for exposure. AppKit delivers a transition on the owning window. The delegate verifies its current owner and window, clears the request and uses [Blood's coalesced wake sentinel][sentinel]. [The AppKit poll][poll] consumes that sentinel without forwarding it as input. An unrelated return can also observe exposure. Every step samples again and the [usual exact receipt check][retry] still owns admission and accessibility publication. A deferred dirty frame cannot itself authorize the first input in a subsequent focus batch.

## Original paired measurements

[The five paired runs](../evidence/blood26-mac-cover/) used one 320 × 160 pt standard Metal window, a 540 × 340 pt opaque AppKit sibling and a 2× backing scale. Only the [Runner][next] window declares a [text node and periodic work](../fixtures/blood26-mac-cover/main.blood). The [driver](../fixtures/blood26-mac-cover/driver.m) uses finite one-shot transitions. Its accessibility query reads the text value from this window's Metal view. The sibling takes key status at coverage and keeps it until close. The resize is to 350 × 180 pt under cover.

The first sustained covered interval on [unmodified Blood](../evidence/blood26-mac-cover/stock-periodic.log) delivered two samples and two draws. On [receipts](../evidence/blood26-mac-cover/ws-periodic.log), two samples produced **67 draws and 65 Runner returns**. With no subscription, [stock](../evidence/blood26-mac-cover/stock-idle.log) stayed quiet and [receipts](../evidence/blood26-mac-cover/ws-idle.log) drew 65 times. The clean controls have no diagnostic hooks, so their zero-valued Metal counters mean unavailable.

A separate [meter](../fixtures/blood26-mac-cover/meter.py) counts submissions at the last onscreen branch [before commit][commit], attaches an independent [presented handler][presented], and counts actual receipt retries and timeouts. On staged profiles it also records [accepted frames](accepted-frame-observation-research.md) and checks published accessibility text immediately after the sync. These are interval deltas. A completion can cross a boundary. Stock has no exact receipt acceptance or retry counters.

| Profile and interval | ms | Samples | Draws | Submits | Zero time | Retries | Accepted | Returns |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [Stock](../evidence/blood26-mac-cover/stock-meter-periodic.log), covered | 1155 | 2 | 2 | 2 | 2 | – | – | 2 |
| [Receipts](../evidence/blood26-mac-cover/receipt-meter-periodic.log), covering | 363 | 1 | 15 | 15 | 14 | 13 | 1 | 18 |
| Receipts, covered | 1102 | 2 | 67 | 65 | 65 | 65 | 0 | 65 |
| Receipts, after resize | 1110 | 2 | 67 | 65 | 65 | 65 | 0 | 65 |
| Receipts, after covered restore | 1101 | 2 | 67 | 65 | 65 | 65 | 0 | 65 |
| [Probe](../evidence/blood26-mac-cover/trial-periodic.log), covering | 369 | 1 | 2 | 1 | 0 | 0 | 1 | 6 |
| Probe, covered | 1154 | 2 | 2 | 0 | 0 | 0 | 0 | 2 |
| Probe, after resize | 1152 | 2 | 2 | 0 | 0 | 0 | 0 | 2 |
| Probe, after covered restore | 1154 | 2 | 2 | 0 | 0 | 0 | 0 | 2 |
| [Receipts, idle covered](../evidence/blood26-mac-cover/receipt-meter-idle.log) | 1107 | 0 | 64 | 64 | 64 | 64 | 0 | 64 |
| [Probe, idle covered](../evidence/blood26-mac-cover/trial-idle.log) | 1155 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

There were no receipt timeouts. Ordering out had zero settled work in all five sampling runs. The probe's 17 within-subscription gaps were 498.1–502.1 ms, excluding the hidden pause. One draft per update remained. No Kit sampling change is indicated.

**Exposure cost.** Elapsed time starts immediately before moving the sibling. The first column of each pair uses the first positive drawable time minus the interval's uptime start. The second uses the host's exact acceptance callback. Times are single observations in milliseconds.

| Profile | Partial, idle | Partial, sampling | Full after covered restore |
|---|---:|---:|---:|
| Stock | [No new submit](../evidence/blood26-mac-cover/stock-meter-idle.log) | 113.3 / – | 126.3 / – |
| Receipts | 75.1 / 87.9 | 72.3 / 89.7 | 57.7 / 70.3 |
| Probe | 80.1 / 92.7 | 121.4 / 125.7 | 71.4 / 80.3 |

On the probe, partial exposure first submitted sample 10. Two drops preceded acceptance of sample 11, which arrived during recovery. The accessibility value was still 4 immediately before publication. At full exposure the corresponding transition was 12 to 16. Each reveal fired one exposure wake, including the idle reveal without a timer. A separate warmup wake occurred before the initial key window settled. The observer requested no input. Closing under cover and reopening the same slot with a fresh generation rejected the old handle.

The checker uses each reveal's uptime interval to find the earliest positive Metal presentation across the whole log. The handler can report it after the receipt or even after another checkpoint. Its value must equal the latest sample at presentation. On receipt profiles the first accepted value and `VEIN_FRAME` timestamp must identify that same drawable. The probe also needs one wake between the preceding checkpoint and the first acceptance of each reveal. The optional warmup wake cannot satisfy either reveal.

### Exact presentation times

A serial replay at `875a936` failed on uncover. The independent meter printed `1974089755705750` ns for sample 16 while its accepted frame reported `1974089755705751` ns. The [driver](../fixtures/blood26-mac-cover/driver.m) used `%.0f`, which rounds a half nanosecond to even on this host. The [receipt stage](../patches/blood-v0.0.26-mac-receipts.patch#L1028-L1034) uses `llround`, which rounds positive ties upward. The meter now uses the same bounded integer conversion on its own Metal callback. The checker still rejects an earlier presentation by even one nanosecond. The [windowless replay](../evidence/blood26-mac-cover/replay.txt) exercises the callback with a reproducible half tie. The tables above retain the original measurements.

### A sample between presentation and confirmation

The [December 30 integration capture](../evidence/blood26-mac-cover/arrival/observations.txt) at `234c2e2` failed the first-receipt freshness check. The [partial reveal](../evidence/blood26-mac-cover/arrival/trial-periodic.log#L42-L55) started at uptime `1974498962883416` ns.

| Elapsed ms | Observation |
|---:|---|
| 79.818 | Metal presented sample 10 at `1974499042701376` ns. |
| 85.678 | The consumer received sample 11 at `1974499048561208` ns. |
| 85.748 | The host confirmed the exact frame for 10, serial 9. The previous AX value was 4. |
| 104.818 | Metal presented sample 11 at `1974499067701292` ns. Serial 10 subsequently confirmed it. |

The old driver recorded only the first acceptance time per phase. Serial 10 carries the drawable's time. Its acceptance and AX publication times remain unknown. The historical trace therefore fails both the strict checker and the research replay.

The [driver](../fixtures/blood26-mac-cover/driver.m) now timestamps every acceptance and post-sync AX value. The strict checker still rejects a stale receipt. For the isolated trial, `--research` can document a **negative** result when exactly one new sample arrives strictly between the first presentation and confirmation. It requires the very next positive presentation and exact receipt to carry that sample. Both receipts and their matching AX publications must complete before 200 ms from the same reveal start. An arrival at or before presentation makes an older frame stale. A different timestamp, premature AX change, displaced wake, lost focus authority or missing recovery evidence fails the replay. The original windowless input and frame identity checks still apply. A completed research run leaves the production rejection in place.

### A sample before presentation

The [next serial run](../evidence/blood26-mac-cover/stale/observations.txt) at `e6f2b80` measured a different failure. The probe submitted sample 10 at +17,065 µs. Sample 11 arrived **1.582376 ms before** the first positive Metal presentation. The [partial reveal](../evidence/blood26-mac-cover/stale/trial-periodic.log#L44-L61) began at uptime `1975187600123166` ns.

| Elapsed ms | Uptime ns | Observation |
|---:|---:|---|
| 85.124209 | 1975187685247375 | The consumer received sample 11. |
| 86.706585 | 1975187686829751 | Metal presented sample 10. |
| 102.040917 | 1975187702164083 | The host confirmed 10, serial 9. Current sample was 11 and previous AX was 4. |
| 102.085417 | 1975187702208583 | The view reported AX 10. |
| 120.039876 | 1975187720163042 | Metal presented sample 11. |
| 124.301084 | 1975187724424250 | The host confirmed 11, serial 10. Previous AX was 10. |
| 124.335667 | 1975187724458833 | The view reported AX 11. |

Both checks reject this run with `stale first drawable partial`. Recovery within 200 ms cannot make the first presentation current. The probe saved covered work, but the ordinary sample can change after submission and before presentation. This rules out adopting this deferral on the measured host.

## Reproduction, limits and rollback

Run serially on an interactive Apple Silicon desktop using the [verified pin](toolchains.md). See [machine, commands and failures](../evidence/blood26-mac-cover/measurements.txt) and the [trace assertions](../fixtures/blood26-mac-cover/check.py). The two [windowless controls](../fixtures/blood26-mac-receipts/receipt_tests.blood) verify pending, stale, foreign, zero-time and unfocused refusal on both the receipt and probe sources. No actual pointer or key input was generated.

**Full counterexample reproducer.** Run `scripts/run-mac-onscreen-gates.sh "$pin" --cover` with `VEIN_COVER_CONTROLS_ONLY` unset. It runs all five profiles in idle and periodic modes, including the experimental trial with its research checks. A stale first drawable exits nonzero under real timing. A later clean run cannot overturn either failure.

**Controls only.** Run `VEIN_COVER_CONTROLS_ONLY=1 scripts/run-mac-onscreen-gates.sh "$pin" --cover` to build all five, run both windowless controls on both stages, verify the published evidence and run only stock, ws, stock-meter and receipt-meter onscreen in both modes. A successful exit applies only to these controls and evidence checks. Both modes of the launcher require the two archived counterexamples to fail for their exact reasons.

**Offline replay.** The [current manifest](../evidence/blood26-mac-cover/stale.sha256) covers the original ten measurements, both failures and all three preceding cover manifests. The [negative tests](../fixtures/blood26-mac-cover/test_negatives.py) assert exit 1 and the complete diagnostic in strict and research modes. They also delay the stale callback and use synthetic timing changes on scratch copies to test frame identity and the AX deadline.

```sh
shasum -a 256 -c evidence/blood26-mac-cover/stale.sha256
python3 fixtures/blood26-mac-cover/check.py evidence/blood26-mac-cover/*.log
python3 fixtures/blood26-mac-cover/test_negatives.py
python3 fixtures/blood26-mac-cover/test_check.py
scripts/check-invariants.sh
```

To reproduce the failures directly, run these commands separately. Each exits 1.

```sh
python3 fixtures/blood26-mac-cover/check.py evidence/blood26-mac-cover/arrival/trial-periodic.log
python3 fixtures/blood26-mac-cover/check.py --research evidence/blood26-mac-cover/arrival/trial-periodic.log
python3 fixtures/blood26-mac-cover/check.py evidence/blood26-mac-cover/stale/trial-periodic.log
python3 fixtures/blood26-mac-cover/check.py --research evidence/blood26-mac-cover/stale/trial-periodic.log
```

Verify the [original cover inputs](../evidence/blood26-mac-cover/inputs.sha256), [rounding correction](../evidence/blood26-mac-cover/replay.sha256) and [first archived failure](../evidence/blood26-mac-cover/arrival.sha256) against their respective revisions.

```sh
(
  set -eo pipefail
  for pair in '875a9364b79d988bc956d5430b65c844096050d6 inputs' \
              '234c2e2f810d48b09f439ac8ef7f494025b94cec replay' \
              'e6f2b80055e6633c3a73bcb67c438f8e3abdafae arrival'; do
    snapshot=$(mktemp -d)
    git archive "${pair% *}" | tar -xf - -C "$snapshot"
    manifest=evidence/blood26-mac-cover/${pair#* }.sha256
    cmp "$manifest" "$snapshot/$manifest"
    (cd "$snapshot" && shasum -a 256 -c "$manifest")
  done
)
```

Seven earlier manifests still pin the launcher at `8723690`. To verify those snapshots offline, compare the recorded manifests and check their inputs in a temporary copy of that revision.

```sh
(
  set -eo pipefail
  snapshot=$(mktemp -d)
  git archive 872369053fbe0123303467a3cc9e12512de92109 | tar -xf - -C "$snapshot"
  for fixture in active focus-repaint hierarchy navigation outline-posts restore visibility; do
    manifest=evidence/blood26-mac-$fixture/inputs.sha256
    cmp "$manifest" "$snapshot/$manifest"
    (cd "$snapshot" && shasum -a 256 -c "$manifest")
  done
)
```

**Keep the probe experimental.** The sampled partial reveal was slower than the control and exceeded 100 ms. This is an exposure measurement, with no input-to-frame percentile or scanout claim. The 200 ms replay limit checks timely recovery. The separate idle reveal excludes assistance from periodic sampling. It grants no release qualification. Repeated timing trials, physical input under overlapping focus and exposure, startup behind a cover, active animation, other window types, multiple Runner slots, Spaces and different displays remain unverified. AppKit queries establish neither screen reader delivery nor speech. No energy, memory, GPU residency or other host claim follows.

Discard the disposable archive to roll back. The [normal receipt stage](../scripts/stage-blood26-mac-host.sh) has no dependency on this experiment. Retire the probe when the chosen upstream pin or receipt stage reproduces progress, current exposure, safety and quiet intervals without it. Recheck the source, waits, callbacks and generation rules before considering any other pin.

[commit]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/metal_mac.m#L7424-L7466
[presented]: https://developer.apple.com/documentation/metal/mtldrawable/addpresentedhandler(_:)
[visible]: https://developer.apple.com/documentation/appkit/nswindow/isvisible
[occluded]: https://developer.apple.com/documentation/appkit/nswindow/occlusionstate-swift.property
[change]: https://developer.apple.com/documentation/appkit/nswindow/didchangeocclusionstatenotification
[time]: https://developer.apple.com/documentation/metal/mtldrawable/presentedtime
[delegate]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L2229-L2376
[kind]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/spec.blood#L75-L103
[draw]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L2352-L2376
[timers]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L1202-L1246
[sentinel]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L704-L719
[poll]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/mac/shell_mac.m#L3343-L3353
[mini]: ../patches/blood-v0.0.26-mac-receipts.patch#L1074-L1095
[arm]: ../patches/blood-v0.0.26-mac-receipts.patch#L1122-L1147
[blur]: ../patches/blood-v0.0.26-mac-receipts.patch#L284-L311
[handler]: ../patches/blood-v0.0.26-mac-receipts.patch#L1025-L1047
[retry]: ../patches/blood-v0.0.26-mac-receipts.patch#L92-L136
[wait]: ../patches/blood-v0.0.26-mac-receipts.patch#L216-L226
[rune]: https://github.com/anomalyco/rune/blob/ef8aafd3d218935f9fcfbe1bb697804f3c95f39a/crates/rune-window/src/macos/occlusion.rs#L23-L74
[rest]: https://github.com/anomalyco/rune/blob/ef8aafd3d218935f9fcfbe1bb697804f3c95f39a/crates/rune-host/src/window/state/rest.rs#L43-L115
[next]: https://github.com/anomalyco/blood/blob/5e39bf1df33b6f948a10ad29dc8060682bf0233d/pkg/ui/app/runner.blood#L2574-L2644
