# Delayed hover across three text actions (#315)

This independently exercises the out-of-flow declaration with a delayed,
decorative, click-through tooltip inside the first Hug child of a normal
horizontal Row. The links are text leaves with the public click and
keyboard-focus behavior (the available semantic role is Button). There
is no host event interception, overlay input handler, or second timer
system.

Run the existing measured anchor-flow gate:

    scripts/web-anchor-flow27.sh --hover "$pin27" "$new_evidence_directory"

The optional evidence directory must not exist. On arm64 macOS this
also runs a scoped native direct scene witness through the measured
offscreen host. Use `--hover-web` to replay only the two browser host lanes
when the exact native witness has already been recorded. Both browser hosts use their exact existing opt-in
profiles, original measured imports, one identical Wasm and the real
browser event path. The browser journeys cover 358 and 700 CSS pixels
with Canvas 2D and actual WebGPU, with ordinary fonts or an explicitly
registered Figtree face.

A cold pointer enter schedules a 200 ms delay using the normal
`Cmds.after` path. The page starts with real keyboard focus on Guide
and measures all three controls before hover and when the tooltip
appears. A single real pointer move then goes to API's original
position, without reacquiring the target after opening. The opt-in
must leave all three allocations stable, close on departure, preserve
focus until a real click, and fire exactly one API action. A quick
re-entry/departure must not reopen from an expired delayed action.
An otherwise identical declaration with the opt-in disabled is the
paired counterexample; it must change normal-flow geometry. Its actual
hover and click outcome is recorded, not presumed to be a missed click.

The shipped browser host's accepted state observer and actual DOM
control bounds provide the interaction evidence. An independent
replay of the same measured module via the public `openWindow` binder
matches all three admitted control bounds, verifies the delay at the
exact boundary, and reads the visible tooltip and link text runs.
Representative actual screenshots are retained with the requested
evidence directory. No physical-input or OS assistive technology
qualification is claimed.

## Observed result

All 16 actual browser journeys pass their respective positive or paired
counterexample assertions. The native direct witness passes at both
widths, with the same positive and counterexample outcomes. Under
ordinary text, API's x coordinate remains 69.08 pt when the opted
tooltip opens, whereas the legacy declaration moves it to 187.77 pt.
Registered text has the same distinction (68.40 versus 179.79 pt).
A direct move to API's original centre immediately reaches API only
on the opted path. The counterexample loses hover until the click
reacquires API after closing; both correctly fire at most once. The
positive path retains focus until click and the cancelled delay never
reopens. This qualifies the Row hover interaction, not a new link role
or a general tooltip API.
