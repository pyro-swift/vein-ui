# E01 named keys during refresh · Blood 0.0.27

**Counterexample reproduced on both Mac controls.** During a 1 Hz refresh, Tab and Shift-Tab each moved focus zero times. Space made zero edits in Search jobs. All six keys reached Runner. [#291](https://github.com/pyro-swift/vein-ui/issues/291) remains open. This opt-in gate succeeds when it reproduces those losses.

| Control and gesture | Refresh arm (ns) | Original KEY ts (ns) | Matching presentation (ns) |
|---|---:|---:|---:|
| [Ordinary Tab](control.txt#L55-L59) | 1986602676650250 | 1986602678739583 | 1986602700393417 |
| [Ordinary Shift-Tab](control.txt#L72-L76) | 1986603676309375 | 1986603678605125 | 1986603700392292 |
| [Ordinary Space](control.txt#L143-L147) | 1986605674971208 | 1986605677644416 | 1986605700390000 |
| [Outline Tab](control.txt#L215-L219) | 1986609331555625 | 1986609332581125 | 1986609350385959 |
| [Outline Shift-Tab](control.txt#L232-L236) | 1986610331788125 | 1986610332911666 | 1986610358718251 |
| [Outline Space](control.txt#L303-L307) | 1986612331907333 | 1986612333068750 | 1986612350382917 |

The [producer](../../fixtures/blood27-mac-navigation/navigation.patch) used one fresh child per profile. It checked the child's focused window, sent each key pair to that PID once and read the focused element after each stroke. The [ordinary](control.txt#L1-L26) and [outline](control.txt#L164-L189) summaries give the producer's Shift flag and offsets, then each child log gives Blood's own key code and timestamp. The producer kept the 230 ms Tab and 120 ms text intervals and watched the child's refresh arms for the three targets.

- Tab left focus on the Dark mode button. Settled Shift-Tab moved to Process exam, then two Tabs reached Dark mode and Search jobs.
- Shift-Tab left focus on the empty Search jobs field. Settled Tab moved to Clear and Shift-Tab returned to Search jobs. Each child had one initial focus on Workers and eight subsequent settled moves.
- Space left the focused value at `Worker`. A fresh zero gave `Worker0`. A fresh Space appended one trailing space, shown as `[Worker0 ]`. Both children logged eight editor changes, callbacks and query revisions. The visible status showed zero confirmed job actions. It does not count every possible button activation.

The [checker](../../fixtures/blood27-mac-navigation/check.py) requires the key strictly inside its own refresh, a same-timestamp pending refusal while focused, and a display citing the exact arm. [Runner](../../patches/blood-v0.0.26-mac-receipts.patch) checks host, window, device, layer, revision and serial before the [display trace](../../fixtures/blood27-mac-field-route/delivery.patch) can print. The log omits the raw identity tuple and host-side modifiers. Both children emitted an IMK wake-up warning while moving to Clear. No system IME, physical keyboard, VoiceOver, scanout, changing focus chain or bound-field qualification. The original profiles and application are unchanged.

## Replay offline

From the repository root run the following commands.

```sh
record=evidence/blood27-mac-navigation
fixture=fixtures/blood27-mac-navigation
(cd "$record" && shasum -a 256 -c traces.sha256)
python3 "$fixture/check.py" "$record/control.txt"
python3 "$fixture/test_navigation.py"
```

The [first gate](initial.txt#L52-L59) stopped at an extra input-free setup refresh. The [second](startup.txt#L27-L35) stopped at a second startup paint. Both failed their original checkers. The final checker validates each startup display and allows one fully settled refresh during the fourth setup focus check. The offline tests recheck both earlier traces. The table uses a separate [fresh run](control.txt) with this checker and the unchanged producer. Neither a missed overlap nor a partial pair qualifies.

## Reproduce serially

Recorded on 2026-12-30 on arm64 macOS with Metal. Reuse the [instrumented E01 controls](../blood27-mac-field-route/6d705c2/README.md#reproduce-this-revision), Kit `88677cb` and the [Blood pin](../../docs/blood27.md#reproduce-locally). Set `kit` and `pin` to absolute paths. Build once and set `stage` to the first evidence directory printed by the build.

```sh
export VEIN_FIELD27_KIT="$kit"
scripts/mac-field-live27.sh "$pin" --field-route27-control --build-only
scripts/mac-navigation27.sh "$stage" --typecheck-only
scripts/run-mac-onscreen-gates.sh "$stage" --navigation27
```

Use an isolated session with existing Accessibility and event posting access for the last command. The [runner](../../scripts/mac-navigation27.sh) copies and [verifies](../../fixtures/blood27-mac-navigation/control.sha256) both control executables, the entry points, profile switches and E01 producer. Only the copied producer changes. Its resulting SHA-256 was `8a2a006d26c2f9e1924800872a3aae2be95581c533c18f1ab38cc7ba8b2d80b5`.
