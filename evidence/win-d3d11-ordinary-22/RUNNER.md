# Ordinary D3D11 Runner receipt gate

The opt-in Blood 0.0.22 Runner consumes the existing native D3D11 receipt and input authority. It holds one pending frame, confirms only an exact witnessed DXGI presentation, and retains the native input generation and event sequence through the ordinary event queue. The native renderer, host, and stock package stay unchanged. Common Window and RouteDriver entrypoints keep their original provider requirements.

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
