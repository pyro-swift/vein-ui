# Content-sized anchored panel (.27, #302)

Use the existing root overlay with a Fill-width, Hug-height text child.
A short trigger is not its containing block. The Mac direct fixture uses
the real host text provider and compares the resulting text box with an
independent `HostText.wrap` query at the final projected width. Retained
Tree is a separate logical/OutlineText witness, including synthetic
display receipts; it does not establish native text geometry.

The pin deliberately retains the old direct orphan-focus behavior.
This is a characterization test, not certification that returning a
hidden panel can safely regain old keyboard focus.

## Replay

From the repository root on Apple Silicon with Metal access, use the
[0.0.27 release and pristine source](../../docs/blood27.md).

```sh
scripts/panel27.sh "$pin27"
```

The `mac` and `portable` UI postimages are unchanged from `6f091c2`;
neither historical layout patch nor the rebased profile lock is altered.
Test windows are offscreen, 1×; physical input, scanout, independent native
glyph ink and browser-host focus behavior are not covered here.

## Result

Blood source `635fdfc3b31d20361847ba01d5da6d3fd8193937`, released
0.0.27 compiler, arm64 macOS 26.5.2. Exact profile digests:

- `mac`: `56a407a763e0eb6ff0d179b30de6a65586d78d5b533d2edf4e93b22b8db7e2e7`
- `portable`: `a2f3f002ad1a99b4a7c133367414592912559f8cafd4d3ceba7d0cf0f9ea28fc`

**Existing root anchoring supports the witnessed intrinsic height.**
At a constant requested 240-point width, resizing the viewport from
400 to 120 and back to 400 produces these final text-box heights:

| Sample | 240 pt | 120 pt | restored 240 pt |
|---|---:|---:|---:|
| Latin | 32.976562 | 65.953125 | 32.976562 |
| CJK | 32.976562 | 65.953125 | 32.976562 |
| Emoji clusters | 65.953125 | 65.953125 | 65.953125 |
| Three hard-separated lines | 49.464844 | 49.464844 | 49.464844 |

All twelve observations matched the real host wrap query within 0.02 pt.
The emoji sample does not change its line count between these widths, so
it would be wrong to require all languages to get taller when narrowed.
The panel adds 24 pt for the button, with the projection rounded to 1/64 pt.
The button moves with reflow, rejects its obsolete hit location where
the rows differ and accepts the current location. Its semantic parent
and clipped height match the projected panel. Four edge placements flip;
a separate fixed-height panel exposes only 8 pt of its action, with a
visible click accepted and the clipped center rejected. Explicit Escape
and outside dismissal restore the surviving trigger.

**Direct View anchor removal remains a blocker.** A focused panel action
loses its displayed control and semantic node on anchor removal, and the
old coordinates are no longer a hit. Its logical keyboard focus remains
on the hidden action, however. Restoring the same anchor brings the
action back with that stale focus, and Enter activates it once without a
fresh focus request. The historical negative control deliberately
asserts this behavior. A passing characterization is not a successful
focus lifecycle test. It is independent of an initially open browser
panel's DOM focus policy.

Retained Tree uses confirmed logical scopes separately. CJK panel height
is 40 → 56 → 40 pt with OutlineText, without native measurement parity
claims. The old displayed pick is rejected on anchor loss and the
orphan focus is cleared. This does not eliminate the Direct View defect.

The untouched toolchain controls passed 49/49; final focused direct
3/3 (including the negative control), retained 1/1, invariants 7/7.
The first replay matched the host but mistakenly demanded a height change
for the emoji sample; it was corrected against the host metrics and all
four samples replayed.

**Decision:** no new paragraph or panel sizing abstraction is evidenced
by this fixture. Keep #302 open for the direct focus lifecycle issue.
A separate opt-in .27 routing patch can target only descendants of a
hidden portal whose anchor is absent, using the Stable hunk as a starting
point; do not change the shared layout patch or existing profile hashes
(#356). A corrected lane must reject automatic refocus on same-key
return while preserving focus on an unaffected sibling. Re-run this
fixture with the negative expectation explicitly reversed, plus an
unaffected parent control. Native onscreen delivery, browser initial
focus and real screen-reader behavior remain separate gates.
