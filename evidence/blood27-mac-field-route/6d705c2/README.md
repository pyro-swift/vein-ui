# E01 ordered delivery trial at 6d705c2

**PARTIAL — [#287](https://github.com/pyro-swift/vein-ui/issues/287) remains open.** Both Mac controls lost the second `r`. Both opt-in builds applied it once after display. [A separate focus test exposed stale delivery](#limits). The experiment ran in disposable development copies on 2026-12-30 UTC. The [original profiles](../README.md) remain unchanged.

## Check the saved traces offline

Run from the Vein repository root. Each trace records the producer’s focused AXValue and child log for ordinary E01, then outline.

```sh
record="$PWD/evidence/blood27-mac-field-route/6d705c2"
fixture=fixtures/blood27-mac-field-route
(cd "$record" && shasum -a 256 -c traces.sha256)
python3 "$fixture/check-overlap.py" "$record/control.txt" --synchronized --baseline
python3 "$fixture/check-overlap.py" "$record/candidate.txt" --synchronized
python3 "$fixture/test_overlap.py"
```

Without `--baseline`, the checker rejects the control at `DENY`. Baseline mode requires the refusal and FIFO drain. Times below are nanoseconds on one Apple M5 Max, macOS 26.5.2 (25F84), arm64, 2×, Apple clang 21.0.0.

| E01 trace | Refresh arm | Client acceptance complete (`done`) | Matching presentation | Edits | Query and focused AXValue |
|---|---:|---:|---:|---:|---|
| [Control, ordinary](control.txt#L80-L101) | 1984284385981916 | 1984284386945750 | 1984284408528459 | 7 | `Worke 0` |
| [Control, outline](control.txt#L184-L205) | 1984289766476291 | 1984289768754791 | 1984289791850501 | 7 | `Worke 0` |
| [Candidate, ordinary](candidate.txt#L79-L104) | 1984455020725458 | 1984455021635833 | 1984455041581251 | 8 | `Worker 0` |
| [Candidate, outline](candidate.txt#L188-L213) | 1984460325266750 | 1984460326771666 | 1984460349903876 | 8 | `Worker 0` |

The [producer](../../../fixtures/blood27-mac-field-route/synchronize.patch) targets its own child and checks Search jobs focus before each character. It starts after an empty-query refresh displays and sends the second `r` when the next refresh arms at `Worke`. The [checker](../../../fixtures/blood27-mac-field-route/check-overlap.py) matches eight ordered posts, seven one-byte insertions and FIFO reads, named Space, timestamped Runner decisions and each editor, callback and query prefix. Both candidates routed the second `r` (byte 114) after the matching display. The sixth edit advanced the query to revision 7, followed by Space and zero through revision 9.

Both initial pairs were inconclusive. The outline child lost a setup Tab during a pending receipt ([#272](https://github.com/pyro-swift/vein-ui/issues/272)). We saved the first complete replay of each build with fresh children. Another complete replay of each gave the same results. Missing focus or overlap never qualifies.

### Local observations

From the second `r` key timestamp to the first `DISPLAY presented` after `QUERY len=6`, the saved candidate took 61.65 ms ordinary and 64.84 ms outline. A separate successful replay sampled each child with `ps -o rss=` about every 100 ms plus command time. The largest samples were 106.375 MiB ordinary (42 samples) and 106.125 MiB outline (41 samples). These synthetic E01 observations establish neither peak RSS nor [framework budget qualification](../../../docs/framework-exam-budgets.md).

## Reproduce this revision

Set absolute paths for the [Blood 0.0.27 pin](../../../docs/blood27.md#reproduce-locally) (`$pin`), Vein `6d705c2d34493ff9dbf4f8b6f3d97d00b4ac8f17` (`$vein`) and [Kit `88677cb`](https://github.com/pyro-swift/vein-ui-kit/tree/88677cbfc7d288be5b4e2a90f571e3ee13387923) (`$kit`). Keep `$record` from above. The control used identical live scripts and probes from `08944ab` before integration. Kit locked Vein to `496ff9dba82ea412791a683422dfee25512816dc` and Blood to `635fdfc3b31d20361847ba01d5da6d3fd8193937`.

```sh
cd "$vein"
export VEIN_FIELD27_KIT="$kit"
shasum -a 256 -c "$record/inputs.sha256"
(cd "$kit" && shasum -a 256 -c "$record/kit.sha256")
scripts/mac-field-route27.sh "$pin" --baseline
scripts/mac-field-route27.sh "$pin" --ordered
scripts/mac-unmark27.sh "$pin"
fixtures/blood27-mac-field-route/check-range.sh "$pin" --baseline
fixtures/blood27-mac-field-route/check-range.sh "$pin"
scripts/mac-field-candidate27.sh "$pin"
```

Run serially in an isolated interactive session with existing accessibility and event posting access. The [runner](../../../scripts/mac-field-live27.sh) checks the original binaries and lock. Both builds use the same producer, 1 Hz refresh and tracing. The candidate first applies `unmark-accept`, `range`, `ordered`, `unmark-bind` and E01 `search-binding`, in order.

```sh
scripts/run-mac-onscreen-gates.sh "$pin" --field-route27-control
scripts/run-mac-onscreen-gates.sh "$pin" --field-route27-candidate
```

Separately, `scripts/run-mac-onscreen-gates.sh "$pin" --blood27` passed the existing accepted-frame, image-retirement, outline and visibility controls on the original profiles. That run excluded the candidate patches.

Check [input hashes](inputs.sha256) and the following SHA-256 values against the runner’s `inputs.sha256` and `binaries.sha256`. Both generated `replay.swift` files hashed to `f4fb37e84620d8a441560ff36b953911641ef002ee96d896a24d5ff4f604973e`.

| Binary | Ordinary | Outline |
|---|---|---|
| Uninstrumented Kit | `ef085b03738abd5044583b5d4b3c4e6580b271cc318fa4aeb0109c2d17b08755` | `4fa94da9fda580f78178b4aa7c16d471542e909e4e4c5e275bc0202baf88145d` |
| Control `--dev` | `c8c5cc5c55af8a7ce20fd456953274c20a61cc9e91e87349db21380a3a89755a` | `1171a3cd6a5f0438ad89bfc40e454be08e7191dc70954d191bcbab9910820829` |
| Candidate `--dev` | `ed3a27f0af4557a620427735f7474e9a2acea45d97cfc4e4378a2ab845927317` | `a25f2896ea3b797cbbc0596f209ff4fc74185a85c6927e6a3694ddb7d352541b` |

## Offscreen results

The [stock](../stock.log) and [staged](../staged.log) failures reproduced. On `mac` and `mac-outline`, ordered delivery alone passed 24/24 cases. Isolated replacement went from 1/7 to 7/7 on each. Standalone unmark reproduced stock cancellation and passed acceptance, discard and wake checks. Its upstream probe used modified cleanup.

The [combined trial](../../../scripts/mac-field-candidate27.sh) applied the four Blood patches on `mac`, `mac-outline` and `mac-kit`. Each passed the native client checks, [36/36 Runner cases](runner.log) with synthetic receipts, 86/86 unchanged upstream field tests and two selected unchanged Mac shell tests. The Runner logs matched byte for byte.

- Held commits yielded `r`, `rr`, `rré👩‍💻` after settlement, then `rré👩‍💻!`. Controls include cancellation, resumed composition, unmark, UTF-16 endpoints, undo, a full inbox and simulated discard.
- Rejection cases include equal-value rebinding, replacement, disabled or read-only editing, focus transfer, blur, retirement, hide, resize, failed arm, drop, layer or device changes and stale Enter and Space. Fresh edits checked FIFO recovery.
- Only a nonzero generation opts into continuity and active unmark acceptance. Unbound unmark still cancels. A separate `mac-kit` run with the same patch hashes reproduced [strict refusal and unsafe replay](../../../fixtures/blood26-mac-receipts/field_route_tests.blood) as `Worke 0` and `newr`.

## Limits

**Stale delivery reproduced after the 36-case run.** Extend the [focus transfer test](../../../fixtures/blood27-mac-field-route/ordered-tests.inc#L18) on this revision. Queue `INSERT_R` and `COMPOSE` before a single turn. In the first edit callback, move focus to `second` and immediately back to `search`. The native replay recorded two edits. Only `r` was eligible after that interruption.

This revision handles explicit ranges on nonempty `insertText` even for unbound fields. Compatibility beyond the tested cases, empty-string deletion, ranges inherited from `setMarkedText` and an interrupted stale mark followed by fresh composition remain open.

Activation still requires a current display. The trial did not qualify physical typing, system IME, speech, scanout, timeouts under load, multi-window stress or performance. Production adoption requires a binding and range API, compatibility review and renewed stale-input, receipt and input gates on the proposed profiles.
