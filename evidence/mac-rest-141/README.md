# Mac hide and restore input (#141)

Run `scripts/run-mac-onscreen-gates.sh <0.0.22-pin> --rest-routes22`.
The script stages engine d9ca396 with the scheduler from a3fc3f4.
The [staged sources and executable](routes.sha256) include test-only traps
at the read and write entries to the native clipboard. Neither fired.
The test sends synthetic copy, cut and paste shortcuts to the session.
It does not send system keys or read or change clipboard contents.

In the [two-window trial](routes.txt), hiding cancelled marked text and
reclaimed four transient resources. Hidden and awaiting-confirmation
states rejected pointer input, IME edits and shortcuts. Once restored,
focus, value, list selection and scroll matched their original values.
The old stamp could no longer commit. A fresh stamp provided a current
cursor and accepted an edit. Six desktop fixture tests passed.

The first build refused an untyped shortcut list. Explicit i32 values
fixed compilation. A macOS input-method wake-up warning was observed
during the successful trial. Physical IME behavior remains open.
The observed 123.6 ms includes the harness warmup. One trial cannot
qualify latency or savings. No idle threshold or polling default changed.
