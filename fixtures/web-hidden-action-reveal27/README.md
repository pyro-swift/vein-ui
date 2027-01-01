# Optional nested ordinary action witness

The browser fixture retains its existing default journeys. On a built pair
of ordinary and registered-font sites, run
`node fixtures/web-hidden-action-reveal27/browser.cjs <sites> --nested-only`
for the nested cases, or `--include-nested` alongside the default journeys.
These flags are opt-in; neither changes the runtime profile.

The nested model has two explicit vertical Scroll ancestors and one ordinary
button initially outside both viewports. Two visible ordinary markers show
the independently observed outer and inner displacement. A physical Tab
sequence must reach the button only after the reveal; it must then be visible
as a 32-point semantic proxy, have accepted pixels, support Enter and an
actual pointer hit, and allow a real Tab exit to a control outside the
scrolls and then outside the surface. An oversized or disabled offscreen
button must not acquire a visible proxy or move the two markers.

Use the exact profile and artifact receipt from the browser run when reporting
qualification; running a different combined host profile does not qualify an
earlier profile by implication.

For a profile which explicitly qualifies presentation-gap recovery, the
combined proof may add `--presentation-gap` to `--include-nested`. Its
one-shot fault gate additionally requires a healthy status and cleared,
hidden error after a later successful accepted repaint. Persistent rejection
still requires a refusal, and the original profile retains its prior error
contract without this flag. Counter, paint, focus and activation checks are
identical in both paths.
