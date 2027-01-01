# Independent polite event notice

An accepted completion can need an announcement even when its surviving
editor retains exactly the same name, value, role, draft and focus. The
existing `describe_live_polite` value path remains separate.

`View.describe_polite_notice(sequence, text)` is an opt-in declaration on an
existing control, not a second action or a request for new focus. Install
one declaration for the lifetime of the stable owner, initially sequence
zero and empty text. After an accepted action, publish a positive,
monotonically increasing sequence and explicit message. Preserve the
sequence between redraws. The same message on a genuinely new accepted
sequence is a distinct event. A stale/lower sequence cannot lower the
accepted high-water mark; clearing resets text silently. No notice is
inferred from an ordinary description or the removal of another node.

The Web transport admits currently projected Button or TextField owners
(including composite and numeric editors), and does not alter their
semantic values or routes. A duplicate declaration is ambiguous and is not
admitted. A hidden/removed owner loses its admitted lifetime. First
observation, including re-mount or restart with a nonzero sequence, is
silent. Use a different key when replacing the meaning of a continuously
mounted owner. Frames rejected before presentation do not advance the
notice high-water mark. An event that survives to a later accepted frame
can then be delivered once. The latest declared event is not a durable
queue across unpresented frames. Multiple distinct accepted messages use
the existing polite announcer's coalescing.

The declaration-only native/portable profiles expose the same source
method for shared consumers. They do not promise native delivery or
screen-reader speech.

The scoped Web replay uses a real focused composite and a real numeric
editor with independent event notices, signed drafts, and existing
declared ranges. It checks repeated same-text events, stale/clear events,
unrelated redraws, real IME, rejected presentation followed by recovery,
retirement/re-mount, restart, unchanged control identity and tab order,
and the earlier value-based live path. Actual frame owner validation is
separate from browser live-region DOM writes. No speech, physical input
or native platform AT claim is made.

Reproduce the Web gate with

```sh
scripts/web-anchor-flow27.sh --polite-notice BLOOD_0_0_27_PIN NEW_EVIDENCE_DIR
```

Use the pinned compiler and local Chrome/Playwright installation. For
declaration-only source profiles, run

```sh
scripts/polite-notice-declaration27.sh BLOOD_0_0_27_PIN PINNED_D3D11_RENDERER
```
