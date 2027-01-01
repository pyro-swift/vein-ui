# Direct nonmodal outside dismissal (#421)

Ordinary Window/Runner and Web Surface use their existing shared host input
driver. The new opt-in profiles admit an explicit nonmodal outside dismissal
only when the accepted overlay scope has one unambiguous scoped Escape
binding. The actual picked anchor's mounted ancestry is exempt, rather than
a guessed backdrop region. A frozen pointer batch carries the same accepted
overlay and shortcut receipt. The original shortcut stays retained through
capture cancellation, and its live target and accepted scope are checked
again before the action. The matching left release is consumed; a different
press or host cancellation retires that gesture. A fresh click routes normally.

The low-level Scene's explicit dismissal helper and the retained Tree owner
remain unchanged. Non-dismissable or unbound nonmodal panels keep their
ordinary base behavior. No new modal barrier, renderer or input router is
introduced. This is an opt-in profile; predecessor profiles are unchanged.

Run `scripts/direct-outside27.sh` on arm64 Mac and
`scripts/direct-outside-web27.sh` for the exact ordinary and registered Web
hosts using the same Wasm build. The native offscreen fixture tests admitted
host events, cancellation, nested anchors, dropped and frozen accepted
routes, marked-state dismissal and raw/retained controls; it does not test
physical OS IME or assistive-technology delivery. A synthetic direct Escape
while marked suppresses dismissal until an explicit unmark, unlike the
retained Tree's separate key adapter. The Web fixture uses actual Chrome
pointer and keyboard events and a CDP marked-input journey.
