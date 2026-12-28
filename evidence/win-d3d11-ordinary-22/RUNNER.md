# Ordinary D3D11 Runner receipt gate

The opt-in Blood 0.0.22 Runner consumes the existing native D3D11 receipt and input authority. It holds one pending frame, confirms only an exact witnessed DXGI presentation, and retains the native input generation and event sequence through the ordinary event queue. The native renderer and stock package stay unchanged. The optional Win host adds only a scope-limited native release permit. Common Window and RouteDriver entrypoints keep their original provider requirements.

After the exact composed D3D11 stage described in [README.md](README.md):

```text
python3 scripts/stage-win-d3d11.py <workspace> --runner-receipts-only
```

Use a typed root providing `ui.WindowHost` and `ui.WinReceiptHost`, then `ui.app.Runner.open_win_receipts`. The normal D3D12 and existing D3D11 engineering profiles do not select this Runner. Inside the optional overlay, Runner.next, close, send and run require the typed WinReceiptHost provider even if normal Runner.open is chosen. Common Window and RouteDriver entrypoints and the non-overlay stock build do not.

The patch retains the original Runner tests and adds exact receipt/stale-tag and bounded static recovery tests. The Scene accepts Displayed only from the matched native witness; input becomes available only after successful native generation and AX promotion. Drop, unknown, timeout, arm/submit failure, or promotion failure withdraws input and requests one later rebuild. If that attempt also fails, the window may remain visible but inert until application work or a fresh native epoch; no repeated recovery wake is scheduled. Production recovery beyond that bound remains open. Composed IME and clipboard commands are refused in this explicit experiment until their native custody is independently exercised.

## Reproduction

- Blood source `0d07ddcf89721ce27cff19f8a346029fc0f28937`, canonical Vein Windows chain and the D3D11 overlay in #203.
- Kit consumer source matches the Blood package files at `a8973efd59f5f536ce3406eca155a5e6fdbdd697`. Stage its `examples/window-counter` and generate the ordinary `kit_window_root`. Apply [runner-fixture.patch](../../patches/blood-v0.0.22-win-d3d11-runner-fixture.patch) to that generated root (not product sources).
- Build `kit_window_root.main` as `counter.exe` with the pinned Blood compiler. Run [runner-probe.ps1](runner-probe.ps1) in the native interactive session, passing the directory of the owned executable.
- `python3 scripts/test-stage-win-d3d11.py <composed-workspace> --runner-receipts-only` verifies positive staging, stale/double-stage and Git worktree refusal, and rollback.
- Test `pkg/ui/app/runner.blood` and the common test namespaces in the baseline comparison below with `BLOOD_NO_VERDICT_CACHE=1`.

## Native Windows evidence

Initial seam counter SHA256 `866c840f950d405467610802d967bf96fefdd0ee8fba3b409ccfb13631094a8e`: all native witness checks passed. The bounded-retry follow-up counter SHA256 `9af37cb55550326b9d0fd70f28d283e708b310381696270440ff50a471e0430c` passed all checks on one exact-artifact repeat, with unchanged hashes and clean exit 0. Its first run passed initial/fresh/stale UIA, resize and minimize/restore checks but the native pointer invocation did not route. Pointer reliability is not qualified; the cause of the intermittent failure is unconfirmed.

- Exact native receipt promoted and initial tagged UIA tree available.
- A fresh UIA button invocation changed the counter once.
- Old UIA provider rejected after resize; fresh provider routed.
- Old provider rejected after minimize/restore; fresh provider routed.
- Native pointer click delivered only to the owned HWND and routed.

These are programmatic native inputs, not human physical input. This evidence does not cover the production Aortask binary or the separate strict GPU-custody profile.

## Baseline comparison

Fresh exact composed D3D11 staging was used for each run. The test verdict cache was disabled. Common tests were run at the initial seam; the follow-up touched only the Win Runner. Its selected Runner suite was 34/34; the final strengthened static recovery assertion was rerun alone, 1/1 with zero refusals.

| Local test | Unmodified .22 D3D11 | Receipt Runner |
|---|---:|---:|
| Runner tests | 32/32 passed | 34/34 passed |
| Unrelated guide reach refusals | 1 | 1 |
| Common tests | 206/209 passed | 206/209 passed |
| Common test reach refusals | 0 | 0 |

Both common runs failed the identical three tests with identical diagnostics: multi-window parked-target host assertion at `window_host_tests.blood:866`, the native C IME FIFO test (`IoError`), and native C clip-band compiler test (`IoError`). The unrelated guide manifest lacks the Ffi and Unsafe capabilities in both Runner runs. No changes to these tests.

Common targets:

```text
blood test pkg/ui/contract_tests.blood pkg/ui/engine_motion_tests.blood pkg/ui/input_handler_tests.blood pkg/ui/measure_text_tests.blood pkg/ui/round21_field_tests.blood pkg/ui/run_tests.blood pkg/ui/s_tier_input_tests.blood pkg/ui/wave_b2_tests.blood pkg/ui/window_host_tests.blood pkg/ui/window_run_tests.blood
```

The exact stage and deterministic static recovery passed; the common suite has no observed regression from the same baseline. Native pointer reliability remains an open qualification gap.

## Captured release across a visual frame

A static counter with periodic refresh disabled reproduced the previous lost click: native Down carried generation 1, but Up was enqueued with generation 0 after the press paint closed ordinary admission. It never triggered the action.

The continuation retains only the exact admitted ordinary left-button grip. A paint is eligible only with the exact prepared/displayed route geometry, blockers, owner targets, field revisions, and binding block. The normal generation is still closed while its receipt is pending. A matching native release receives the original nonzero press generation and increasing sequence; one native claim becomes available only after real receipt confirmation and live authority revalidation. Resize, hide, focus/capture loss, new Down, changed routes and failed receipts cancel rather than dispatch. No general stale event is admitted.

### Reproduce the focused diagnostic

Apply [the static consumer and read-only observer patch](../../patches/blood-v0.0.22-win-d3d11-runner-gesture-fixture.patch) to the generated counter workspace after this overlay. The observer adds only an own-window generation query and actual pointer enqueue record, not a different render or input policy. Build the same `kit_window_root.main` as `counter.exe`. Run [gesture probe](runner-gesture-probe.ps1) in its native interactive directory with `-Delay 24`, `-Delay 80` and `-Delay 120`. The [held-resize probe](runner-gesture-resize-probe.ps1) adds an explicit native resize between a fresh Down and its Up. These are programmatic owned-window inputs, not physical human input. No raw process or user telemetry is required.

The portable [native permit test](runner-gesture-permit.c) compiles with `clang -Wall -Wextra -Werror -I <workspace>/pkg/ui/win`. It exercises invalid generation, down/sequence/time/button, claim before promotion, repeated claim, new Down, revocation, and repeated same-paint hold. Runner and authority local tests ran 59/59 on final source; the single unrelated guide manifest still refused reach. The earlier 209 common tests were not repeated for this follow-up.

| Native diagnostic | SHA256 | Result |
|---|---|---|
| Static three planned delays, 24/80/120ms | `4b29e71ff6abe6cb13b892045d84bc2c6dad86229b494bf1474553fb3271dee0` | 3/3: exactly one click each, stale refresh provider rejected, clean exit and unchanged digest |
| Final guarded static plus held resize, 24ms | `26baf866cccc1a8f8ad5c83d6b3127160889d7e073122a02c45bbfcfce2e769b` | Positive native release from closed general generation while pending; old permit revoked on resize and stale Up never changed Count; clean exit and unchanged digest |
| Final uninstrumented original 500ms refresh counter | `f2b90f96f0508c77139d6b5172c760da69e1f246aded295b52b83a1546a66559` | Initial/fresh/stale UIA, resize and minimize/restore checks passed; original immediate pointer trial did not route |

At 24ms, both actual static Add and Refresh release enqueues held the exact old nonzero permit while the general generation was zero and a real receipt was pending. At 80ms and 120ms the same exact gesture survived the confirmed visual frame's generation transition. Changed geometry never inherited the permit. The original dynamic probe does not verify foreground or generation, and its missed pointer action remains open; the controlled static witness does not establish dynamic product click reliability or production readiness.

### Native queue provenance

The release permit is now restricted to explicit native pointer ingress. The window procedure consumes the exact queued `DispatchMessage` HWND/message/parameters once at entry. Only its queued button handler passes native provenance to the inbox. Raw FFI events retain ordinary generation admission; a raw Down cannot mint a native release and a raw Up cannot acquire or consume the captured permit. The normal source and event envelope are otherwise unchanged.

The updated permit C test passes the raw Down/Up negative cases. Final source Runner and authority tests again executed 59/59 successfully; the same unrelated guide manifest refused reach.

The latest fixture adds a test-only raw FFI injection message to the own synthetic counter. Run [origin probe](runner-gesture-origin-probe.ps1) with `-Delay 24` after staging the current gesture fixture patch. Exact diagnostic SHA256 `8dbb4d696aeec19f3784c307d27e435a994fb473080648cd487c4b6c0aa48221`, clean exit 0, unchanged artifact digest. Both actual queued native clicks delivered their matching old generation while the general generation was zero and the receipt pending. The negative case invoked the real `blood_ui_post_event` Up at the owned Add button while its native release permit was held and the general generation was zero. The enqueue witness recorded raw provenance and generation zero, with the permit still nonzero; the counter did not change after either the raw event or the subsequent native release used to clean up the owned capture. No user or external-window inputs were tested. Dynamic product pointer qualification remains open as above.
