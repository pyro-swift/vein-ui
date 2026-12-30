# Space in an editable Mac field during redraw

This [#291](https://github.com/pyro-swift/vein-ui/issues/291) experiment applies only to disposable Blood 0.0.27 workspaces after the [four #287 patches](../../scripts/mac-field-patches27.sh). Run the headless probe on an arm64 Mac with Metal.

```sh
scripts/mac-field-space27.sh /path/to/Blood-0.0.27-pin
```

The [Space patch](field-space.patch) leaves the normal profiles and Kit lock unchanged. For a disposable E01 build only, apply [the Search jobs opt-in](field-space-search.patch) after [search-binding.patch](../blood27-mac-field-route/search-binding.patch). A plain `View.field` opts in with both `binding_generation` and `ordered_space: true`. Use a fresh nonzero generation for every external replacement, even with equal text.

Runner checks the visible control, confirmed field layer and live declaration alongside the existing edit basis. The field must claim unmodified Space, including repeat. A focus-owned key binding, field input handler, scoped Space shortcut, overlay or changed declaration position prevents the exception. So does an active preedit. The Mac inbox sets bit 31 on a bound field's Space pressed during native composition so a subsequent coalesced clear cannot erase that fact. The original modifier and repeat bits remain intact. Runner rejects Space tied with the start of a new editing interval before checking modifiers. This also covers keys carrying the composition bit.

Runner retains the original key and ordered tail through a pending presentation. The native FIFO still owns text bytes. After settlement the same Scene key path performs the edit. The experiment never synthesizes a commit or retries a rejected key. Button activation and Tab retain the ordinary receipt checks.

## Headless evidence

On the four-patch control, the mixed sequence of Space, `r`, Space, repeated Space and a composed run produced two edits. The [opt-in case](field-space-tests.inc) requires all five intermediate values in order with the receipt resolved either before or after polling. A separate caret test inserts a single Space into `Worker0` to obtain `Worker 0`. The original [stale activation case](../blood27-mac-field-route/ordered-tests.inc) also runs unchanged.

The first 62 cases missed a timestamp tie. With the receipt clock frozen, a mark, Space and clear followed by an equal-text rebind delivered one stale edit to the replacement. The regression requires zero edits to either draft and exactly one edit to the replacement from a fresh Space one nanosecond later. With the corrected guard, `mac`, `mac-outline` and `mac-kit` each passed 63/63 cases, including the [51 shared text controls](../../scripts/stage-mac-field-probe27.sh).

## Qualification limits

The synthetic receipt clock checks event order and ownership. The [live E01 controls](../../evidence/blood27-mac-navigation/README.md) lack this opt-in. Live delivery, saturated inbox behavior for Space, physical input, system IME, VoiceOver and scanout remain unverified.

The [native Mac framework exam](../../docs/framework-exam-budgets.md) remains pending for this experiment. A headless field has no visible latency measurement or 100,000-record collection. Before promotion, measure cold start (≤1,000 ms), input-to-visible p95 (≤100 ms), peak process RSS (≤512 MiB) and realization (≤32 rows, ≤128 presented nodes, ≤512 quads and ≤128 text runs) on that workload. The frame timestamps and process memory of the control cannot qualify this host-loop change.
