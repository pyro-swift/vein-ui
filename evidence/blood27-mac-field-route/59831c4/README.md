# Mac E01 field trial at 59831c4

**PARTIAL · [#290](https://github.com/pyro-swift/vein-ui/issues/290).** Both opt-in builds accepted the second `r` during a 1 Hz refresh and delivered it once after display. The focused AXValue was `Worker 0`. The [earlier synchronized control](../6d705c2/control.txt) drained it without an edit and ended with `Worke 0`. Production [#287](https://github.com/pyro-swift/vein-ui/issues/287) stays open. The [original profiles](../README.md) and Kit lock are unchanged.

## Check offline

From the Vein checkout containing this record, verify the files and both outcomes. Omitting `--baseline` rejects the control at `DENY`. The checker’s 18 tests passed.

```sh
record="$PWD/evidence/blood27-mac-field-route/59831c4"
fixture=fixtures/blood27-mac-field-route
(cd "$record" && shasum -a 256 -c traces.sha256)
python3 "$fixture/check-overlap.py" "$record/../6d705c2/control.txt" --synchronized --baseline
python3 "$fixture/check-overlap.py" "$record/candidate.txt" --synchronized
python3 "$fixture/test_overlap.py"
```

## Foreground replay

On 2026-12-30 UTC, the [producer](../../../fixtures/blood27-mac-field-route/synchronize.patch) checked its child’s focused Search jobs AXTextField before each post. After the empty refresh displayed, it typed `Worke` and targeted the next refresh for the second `r`. Each result line reports the independent AX read before printing that child's log.

| Event (ns) | [Ordinary](candidate.txt#L79-L106) | [Outline](candidate.txt#L185-L212) |
|---|---:|---:|
| Refresh ARM | 1986062905303708 | 1986068286290166 |
| KEY ts | 1986062907416041 | 1986068288823833 |
| INSERT ts = ROUTE t | 1986062907475125 | 1986068288879875 |
| INSERT done | 1986062907476250 | 1986068288881125 |
| Matching DISPLAY presented | 1986062930380626 | 1986068309535876 |
| First DISPLAY presented after edit six | 1986062972047209 | 1986068351202417 |

Each matching DISPLAY cites the original arm. ROUTE followed that display, then one POP of byte 114, one EDITOR update, one EDIT and QUERY revision 7 for `Worker`. Named Space and the final zero took the query to revision 9. Seven FIFO reads plus Space yielded eight edits and [ordinary](candidate.txt#L1) and [outline](candidate.txt#L110) AXValue `Worker 0`. Two earlier attempts lost a setup Tab and were inconclusive. [#291](https://github.com/pyro-swift/vein-ui/issues/291) tracks named keys separately.

From the second `r` KEY to the first presentation after edit six, ordinary and outline took 64.63 and 62.38 ms. A second passing pair took 60.84 and 58.35 ms. That pair’s largest child RSS samples via `ps` were 106.25 MiB (40 samples) and 106.203 MiB (42). The [framework budgets](../../../docs/framework-exam-budgets.md) for p95 latency, peak RSS, realized rows and idle work remain unverified.

## Headless regressions

Stock reproduced [3/6 passes](../stock.log) and the two receipt profiles [9/15](../staged.log) each. On both, ordered delivery alone passed 24/24 and isolated replacement went from 1/7 to 7/7. Standalone unmark reproduced stock cancellation and passed acceptance, discard and wake checks with adjusted upstream probe cleanup.

The [combined candidate](../../../scripts/mac-field-candidate27.sh) used the same [four Blood patches](../../../scripts/mac-field-patches27.sh) as E01. On each of `mac`, `mac-outline` and `mac-kit`, native client checks passed, along with [46/46 Runner cases](runner.log) using synthetic receipts, 86/86 unchanged field tests and two unchanged shell tests. Runner logs matched byte for byte. Four more upstream cases per profile passed for inbox saturation, repeat reset, FIFO order and Insert decoding.

- [Ordered edits](../../../fixtures/blood27-mac-field-route/ordered-tests.inc) preserved repeated and composed input. Equal-byte rebinding, disabled editing, retirement and a callback moving focus away and back rejected stale edits. After the round trip only `r` remained and fresh input produced `r!`.
- [Withholding one blur notification](../../../fixtures/blood27-mac-field-route/ordered-tests.inc#L61) previously let `r` through on immediate return. It now leaves the identical draft empty and accepts `!` after redisplay. This models session loss only. The earlier observation of a missed blur in a busy inbox was not retested under that load.
- [Interrupted preedit](../../../fixtures/blood27-mac-field-route/unmark-bind-tests.inc#L97) no longer clears a fresh identical mark. Unmark accepts it once. A [late presentation](../../../fixtures/blood27-mac-field-route/expiry-tests.inc) after the simulated 500 ms deadline cannot authorize a stale edit.
- Six [marked range](../../../fixtures/blood27-mac-field-route/marked-range-tests.inc) cases failed with the earlier `5c91464` unmark binding layer. Unmark now replaces the first character of `old` to give `rld`. Implicit acceptance retains the UTF-16 range across a redraw. Invalid grapheme endpoints drain safely. [Undo](../../../fixtures/blood27-mac-field-route/range-tests.inc#L15) restores selection direction. Typing gives `ol!`, or `o!` after Shift-Left.
- An extra `mac-kit` run covered 17 historical keyboard, resize, text, wheel, identity and receipt cases. One private [receipt test](../../../fixtures/blood26-mac-receipts/receipt_tests.blood#L150) initially refused to compile. All 17 passed after supplying `ui.WindowHost` to `mac_retire` in the test copy. The queue and resize copies also supplied `ui.MacReceiptHost`. The unbound controls still reproduced `Worke 0` and unsafe replay to `newr`.

## Limits

Only the disposable search field opts into continuity and unmark acceptance. Explicit nonempty replacement affects unbound fields too. Ranges travel through the dispatch driver. The [public input test](../../../fixtures/blood27-mac-field-route/range-tests.inc#L80) matches `Input.Commit { text, composed }` and the original `HostEvent.ime_input` signature. `Window.event_input` keeps its signature. The trial extends field records and `MacReceiptHost`, so broader compatibility still needs review.

Partial updates to an existing mark cancel. Empty-string deletion, equal receipt timestamps, focus changes while a timer yields and multi-window load remain open at this revision. No physical typing, system IME, VoiceOver, scanout or sustained performance claim. The [earlier serial Mac gates](../6d705c2/README.md#reproduce-this-revision) covered unchanged profiles only.

## Reproduce

Keep `$record` from above. Use Vein `59831c4aa8920ec0470c1105dc0b9a42d4a55661`, [Kit `88677cb`](https://github.com/pyro-swift/vein-ui-kit/tree/88677cbfc7d288be5b4e2a90f571e3ee13387923) and the [Blood 0.0.27 pin](../../../docs/blood27.md#reproduce-locally) on an arm64 Mac with Metal. Kit locked Vein to `496ff9dba82ea412791a683422dfee25512816dc` and Blood to `635fdfc3b31d20361847ba01d5da6d3fd8193937`. Set absolute paths for the three checkouts or archives.

```sh
cd "$vein"
shasum -a 256 -c "$record/inputs.sha256"
(cd "$kit" && shasum -a 256 -c "$record/../6d705c2/kit.sha256")
scripts/mac-field-route27.sh "$pin" --baseline
scripts/mac-field-route27.sh "$pin" --ordered
scripts/mac-unmark27.sh "$pin"
fixtures/blood27-mac-field-route/check-range.sh "$pin" --baseline
fixtures/blood27-mac-field-route/check-range.sh "$pin"
scripts/mac-field-candidate27.sh "$pin"
```

Run these separately and serially in an isolated interactive session with existing accessibility and posting permissions. The [runner](../../../scripts/mac-field-live27.sh) verifies both original Kit binaries before patching disposable development copies.

```sh
export VEIN_FIELD27_KIT="$kit"
scripts/run-mac-onscreen-gates.sh "$pin" --field-route27-control
scripts/run-mac-onscreen-gates.sh "$pin" --field-route27-candidate
```

| Candidate artifact | SHA-256 |
|---|---|
| Generated `replay.swift` | `f4fb37e84620d8a441560ff36b953911641ef002ee96d896a24d5ff4f604973e` |
| `mac-dev/kit-consumer` | `68d265f1aea01503c400fe74ec4532c9a5b398e16a7e754779ef99cb450cb042` |
| `mac-outline-dev/kit-consumer` | `f3a5e8c01b41e0aa91f75f427ea217c86fd3d74fc66741d531b66df2d3364868` |
