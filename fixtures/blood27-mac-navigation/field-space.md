# Space in an editable Mac field during redraw

This [#291](https://github.com/pyro-swift/vein-ui/issues/291) experiment applies only to disposable Blood 0.0.27 workspaces after the [four #287 patches](../../scripts/mac-field-patches27.sh). Run the headless probe on an arm64 Mac with Metal.

```sh
scripts/mac-field-space27.sh /path/to/Blood-0.0.27-pin
```

The [Space patch](field-space.patch) leaves the normal profiles and Kit lock unchanged. For a disposable E01 build only, apply [the Search jobs opt-in](field-space-search.patch) after [search-binding.patch](../blood27-mac-field-route/search-binding.patch). A plain `View.field` opts in with both `binding_generation` and `ordered_space: true`. Use a fresh nonzero generation for every external replacement, even with equal text.

Runner checks the visible control, confirmed field layer and live declaration alongside the existing edit basis. The field must claim unmodified Space, including repeat. A focus-owned key binding, field input handler, scoped Space shortcut, overlay or changed declaration position prevents the exception. So does an active preedit. The Mac inbox sets bit 31 on a bound field's Space pressed during native composition so a subsequent coalesced clear cannot erase that fact. The original modifier and repeat bits remain intact. A tie at the start of an editing interval cannot prove that a named key belongs to the new draft, so the experiment refuses that Space.

Runner retains the original key and ordered tail through a pending presentation. The native FIFO still owns text bytes. After settlement the same Scene key path performs the edit. The experiment never synthesizes a commit or retries a rejected key. Button activation and Tab retain the ordinary receipt checks.

## Headless evidence

On the four-patch control, the mixed sequence of Space, `r`, Space, repeated Space and a composed run produced two edits. The [opt-in case](field-space-tests.inc) requires all five intermediate values in order with the receipt resolved either before or after polling. A separate caret test inserts a single Space into `Worker0` to obtain `Worker 0`. The original [stale activation case](../blood27-mac-field-route/ordered-tests.inc) also runs unchanged.

On the four patches from `b9d2236`, each of `mac`, `mac-outline` and `mac-kit` passed 62/62 cases, including the original 51 text controls. The gate uses a synthetic receipt clock and a headless client. It establishes neither a live E01 overlap nor hardware key, system IME, VoiceOver or compositor behavior. Saturated inbox delivery and [frame and memory budgets](../../docs/framework-exam-budgets.md) remain unverified.
