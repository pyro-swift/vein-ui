# Inactive button focus boundary

This is a predecessor diagnosis, not support for a focusable disabled
button. It exercises only ordinary Button leaves, with and without an
independently actionable parent. Selection, focus, and activation are
separate observations. No roving or radio policy is declared.

Run against Blood 0.0.27:

```sh
scripts/web-anchor-flow27.sh --focusable-inactive <Blood-0.0.27-pin> [new evidence directory]
```

The runner uses the frozen `web-radio-group` and
`web-font-radio-group` profiles and the same Wasm for both. It executes
the direct Scene fixture and real browser keyboard and pointer input in
Canvas 2D and WebGPU, with both text binders. A successful diagnostic
confirms the current limits, not a new capability.

Observed at the predecessor:

- Choice 3 has DISABLED and no admitted control. Attempting explicit
  focus on it leaves the previous enabled Choice 2 focused. Enter and
  Space then activate Choice 2, not Choice 3.
- Pressing Choice 3's actual screen position cannot focus Choice 3.
  The ordinary row has no admitted target; with an actionable parent,
  the parent gets focus and one activation instead. The browser
  reproduces both cases, retaining the selected Choice 2.
- A normal sequential Tab walk omits the disabled leaf. A held enabled
  press followed by disable, re-enable, and late release does not
  activate. Read-only text remains focusable and unchanged using the
  actual `TextField.read_only` field declaration.
- A direction key on the previously focused enabled Choice 2 reaches
  its declared handler and moves focus to Choice 4 without changing
  selection.

The missing contract is an explicit focus-only leaf. Restoring a disabled
hit or changing the DOM disabled attribute alone would not establish
safe action authority: ordinary disabled leaves are filtered by
projection and membership, and the admitted press route dispatches the
owner's action. A solution must distinguish focus admission from
activation authorization in the shared path, including pointer capture,
default and explicit activation keys, and accepted projection. It
must not turn a disabled descendant into an active target by accident,
fall through to an enclosing action, or add an unintended sequential
stop. Receiver compatibility must be qualified separately.

Native OS accessibility projection, roving/radio focus retention,
dynamic entry replacement, and a new focus-only route are not qualified.
