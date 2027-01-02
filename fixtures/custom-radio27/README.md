# Custom Radio predecessor boundary

This diagnostic uses the frozen Blood 0.0.27 radio-group profile pair.
The four independent modes are horizontal leaf, vertical leaf,
horizontal custom, and vertical custom. A custom item is one real
clickable Row with a painted indicator and label, both explicitly
decorative. The item supplies its own accessible label and typed Radio
checked and selected state. Neither child is an independent control.

```sh
scripts/web-anchor-flow27.sh --custom-radio-baseline <Blood-0.0.27-pin> <new evidence directory>
```

The direct Scene shows the typed declaration, one admitted parent action,
and direction ownership in all four cases. Only the horizontal leaf
receives the existing single-entry qualification. A pointer at the
actual custom indicator reaches the same parent exactly once.

In the current Web host, only the horizontal leaf projects an actual
radiogroup with checked Radio children and a single entry. The vertical
leaf and both custom variants fall back to ordinary buttons with
multiple Tab stops. The horizontal custom variant additionally loses
its explicit left/right direction transport. The vertical variants
retain up/down routing, and all four retain normal pointer activation
and ordinary disabled-member exclusion.

The default runner is a diagnosis, not a release qualification.
To assert the intended behavior independently of the predecessor
outcomes, run the browser with `--require-typed` against the retained
ordinary site (and with `--font --require-typed` against the retained
registered-font site). This mode evaluates actual Radio and checked
semantics, correct orientation, a single selected entry, and explicit
direction delivery in all modes and returns nonzero whenever any is
missing. It does not require any of the predecessor regressions.

Legacy `View.describe_radio`, nondecorative or independently actionable
descendants, overlays, native platform accessibility, and arbitrary
nested control composition are outside this diagnostic.
