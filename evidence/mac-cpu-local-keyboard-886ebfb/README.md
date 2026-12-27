# Exact 886ebfb native attempt: NO-GO

Source `886ebfbaf55e069edd4aca9ad01af69ce110571c`, tree
`8a7f2c38d14d46400bd3c2b61d22a7662513c31e`, private compiled binary
SHA256 `7c34febe54451e23d0fbdf34e00fc6e3b65e39993d58e682e75ff1ff3bc32e07`.
One separately approved finite run, sequential hidden stock negative
and private synthetic fixture. The retained child was reaped after
1,516,631,833ns without watchdog/forced termination. Exit -6 (assertion
abort), zero stdout and zero success markers. Redacted numeric receipt
[native-receipt.json](native-receipt.json), SHA256
`d6444cc27585d683626ae5202072926b76ca422aa1f2e69d3ff55ad4c300f7f1`.
Raw stdout/stderr remain private.

The fixture reached line 59, failing the combined own AppKit
key-window/visible/active-app/occlusion-visible assertion. The individual
false member was not recorded. Earlier assertions passed: empty private
stamp rejected; hidden stock CPU host created and private present/take
refused; stock close returned and stale take refused; private constructor
returned a distinct own host and NSWindow; raw post refused; ordinary
first CPU render returned nonzero and polling completed. No keyed local
draw, synthetic event registration/post/dispatch, page change, or final
private close assertion was reached. OS reclaimed the reaped process,
but programmatic private close was not witnessed.

Source-only explanation: the dedicated constructor deliberately requests
START_HIDDEN. Its initial `UiCpuSurface.show_requested` is zero from
calloc. The constructor only calls `blood_ui_set_visible` when not
start-hidden, and the CPU paint path reveals only if show_requested is
true. The exact fixture never requested reveal before or after its first
ordinary render. That fixture setup omission suffices to explain the
combined visibility failure; the individual AppKit flags were not
measured, so no claim about session activity, local focus or occlusion.
The prior native paint fixture explicitly requests visibility before
first paint (refuses pre-image reveal but sets show_requested), then
lets the successful backing reveal.

Next eligible owner-visible diagnostic, if separately approved,
requests reveal only on its own fixture host before the initial CPU
paint, waits a bounded interval for exact own visibility/key/activity/
occlusion, logs numeric component flags, and closes/reaps on failure.
Preserve exact synthetic event registration and all input/occlusion
safety predicates. The two original failed receipts remain intact;
no retry was performed and no successful keyboard interaction claimed.
