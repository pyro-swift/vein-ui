# Blood 0.0.25 ordinary Mac consumer checkpoint (#201)

**Diagnostic stage only.** The stock Vein and Kit locks remain unchanged. This is
not the release-ready cross-platform stage and does not bypass the engine.

Exact Blood tag `427981f4d5a53da52eaa1f70b75170bd23c2de46`. Apply the two
separately verified #205 atlas patches first, then
`scripts/stage-blood25-mac-ordinary-authority.sh` to a disposable workspace. Discard the workspace if any stage check fails.
Include the added Blood `color`, `gpu`, and `motion` packages in workspace
members. The existing native Mac root explicitly provides
`ui.WindowHost` and `ui.MacReceiptHost` (plus its own existing services).
There is no hidden FFI grant or replacement Runner.

The portable composite carry preserves the existing semantic mark and stable
relationship/diff contract without changing the native wire role ordinals.
The old Mac receipt patch carries the same bounded native drawable mailbox;
the only re-anchor is around the upstream adopt/hotkey cleanup change.
A separate Mac Runner patch uses the existing deferred Scene submission and
confirmation APIs. Failed, injected, unknown, stale, unmatched, zero-time and
offscreen receipts do not grant input. Resize, hide, close and blur retire
ordinary Runner event admission; this does not erase every retained Scene
latch route or qualify other input paths. One outstanding submission per
window bounds work. Accessibility diffs are delayed until accepted native
drawable receipt. Split native overlay presentations settle as non-atomic
Unknown and are refused; modal/menu flows needing such a split are not
qualified (later draws may retry). This is fail-closed, not working modal
parity. If no stamp is prepared, arm returns zero, or submission fails,
a static view may remain inert until independent new work; bounded retry
liveness remains a #201 production requirement. External AX/VoiceOver,
complete physical input, and non-Mac hosts
are also unqualified.

## Reproduction

- Copy `vein25_composite_tests.blood` into `pkg/ui/` and
  `vein25_receipt_tests.blood` into `pkg/ui/app/` in the disposable stage.
- Run `blood --all-errors test pkg/ui/vein25_composite_tests.blood --engine native`
  and `blood --all-errors test pkg/ui/app/vein25_receipt_tests.blood --engine native`
  with the freshly verified release compiler/std-store and no cached verdicts.
  Native tests require an exclusive Mac graphics slot; they only open and close
  their own window.
- The receipt fixture tests positive actual drawable/time and ordinary owned
  host-button dispatch, stale timestamps, mismatched/zero/injected records,
  native resize with new receipt, real offscreen non-display and hide.

Aortask `7383291453a7787466ce0979f6bb8720cc718283` / Kit
`2aad63cf6feaa81db5c164bc6e6e7c1dbb4f79fd` ordinary root type-check and native
link passed with the explicit Mac provider. In the diagnostic workspace only,
two private Kit offscreen test files (`table_paint.blood` and
`table_tests.blood`) and their unused runtime engine dependency were excluded.
A supported stage must keep those fixtures as a separate required package and
complete their Vein engine migration. It must not silently exclude tests or
ship the diagnostic workspace. Twenty-one remaining legacy-engine load errors
(layout/environment/leases) are tracked by #201; no full engine GO.

Previous diagnostic owned/stock-linked candidate SHA256, before the
post-poll clock correction, respectively:
`e428c2015f934969f19f522eced1461a7305635e1098fc4864869fd7fa5cd1ba`
and `2ca609f118bf312ee6de823e0d8645028a8cb37bfc6e70fb0c4c950105a09359`.

Fresh focused verdicts: composite 1/1; Mac receipt 2/2 with actual native
presentation, positive own-host event, resize, rejection, hide. All native test
windows closed. The stock candidate itself opened its own visible window and
ended with native termination exit 0.

## Preliminary actual stock live measurement (NO-GO)

Concurrent 12s read-only sampling,13 samples each. Activity Monitor pre-existing
view/cadence was not changed or independently verified, so not a matched product
gate. No external AX trust; actual stock Pause/minimized unqualified.

| Metric | Aortask diagnostic stock | Activity Monitor |
|---|---:|---:|
| CPU, % one core | 3.989 | 1.146 |
| CPU, % device (18 logical) | 0.222 | 0.064 |
| RSS p95 MiB | 99.83 | 67.36 |
| Physical footprint p95 MiB | 196.31 | 89.16 |

The separate #205 tiny 1Hz headless text/icon fixtures measured 162.88/170.03 MiB
with the shared atlases. This indicates a large residual native renderer floor,
not grounds to claim a causal product comparison or to weaken the release gate.
