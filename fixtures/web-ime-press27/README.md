# Ordinary pointer transfer while composing

A real browser pointer down can transfer Scene focus before the DOM editor
finishes its native composition. In the predecessor's neutral record fixture,
a marked character survives up to `compositionend`, but the edit is rejected
because the old editor no longer owns the accepted field route. The same
character survives ordinary external blur or an explicit commit before the
pointer gesture. The defect is in the host's ordering, not the application's
record identities or validation.

The Web-only successor settles the active, accepted editor via its existing
native composition path before dispatching a pointer down to a unique ordinary
visible button or editor. It verifies the new accepted target against the
original point, identity, parent, role, label, value, flags and geometry. A
changed target is not activated until a fresh pointer gesture. There is no
additional field-edit grant, synthetic click, composition-data copy, or change
to the compiler inputs. Same-editor input, non-primary input, disabled or
ambiguous targets, and overlay/modal routing are not widened.

Run

```sh
scripts/web-modal-authority27.sh <Blood-0.0.27-pin> <new-evidence-dir> ime-press
```

This stages the exact cumulative ordinary and registered-font profiles, links
one shared measured Wasm, and runs the same browser fixture on Canvas 2D and
WebGPU. The acceptance cases use actual Chromium pointer and browser IME
inputs without debugger instrumentation. They cover append, another editor,
external blur, explicit commit, cancellation, same-editor click, a different
removal action, retired editor key reuse, moved target, and changed target
label. The latter two edit-driven changes must consume no old pointer action;
an independent fresh click must work. The original record contains the
committed text exactly once and new or replacement records remain empty.

A separate diagnostic mode (`--diagnose` on the browser script) records the
actual return from the existing edit bridge with a non-pausing observational
breakpoint in this synthetic fixture only. On the predecessor the commit
returned false; on the host-only trial it returned true once. Both used the
same original Wasm and neither committed a cancelled preedit. The paired
ordinary and registered-font trial passed 32/32 uninstrumented journeys, and
the final cumulative fixture passed 40/40, including eight changed-target
controls. ABI checks, render helper checks, and repository invariants passed.

This qualifies the ordinary browser path only, not physical IME hardware,
overlay focus transitions, native platform IME behavior, or other browser
engines.
