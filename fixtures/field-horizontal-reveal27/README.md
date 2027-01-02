# Horizontal field reveal (#471)

A retained ordinary single-line controlled field permits typing through
the browser editor, but a native cancelable beforeinput is prevented.
The accepted Blood edit synchronizes the value through the DOM value
setter. Chromium moves the collapsed selection to the correct end of
the newly accepted string without revealing that caret. Calling
setSelectionRange on the same value, or setRangeText on an independent
browser input, also does not restore native reveal.

The witness uses two ordinary fields with identical 13px fonts and a
50px browser input content box (70px presented rect with 10px horizontal
insets). Compare their actual value, UTF-16 selection, focus, browser
scroll extent and screenshot ink against a native input with the same
computed presentation. This is not moving the field into a parent
viewport or changing the editor rectangle.

The same editor-only opt-in patch is available from the exact stock
profile (`web-field-horizontal-reveal`) and the existing current
Web profile
(`web-font-radio-group-wrapped-runs-passive-leaves-field-presentation-disabled-progress-separator-horizontal-reveal`).
No old profile locks, ordinary interfaces or ABI records change.

## Behavior

Only a real accepted DOM value overwrite can require the extra reveal.
The editor still submits one accepted edit and reconciles the same value,
selection and identity. If the accepted caret is collapsed, the native
element still owns focus, and the input is an ordinary overflowing
left-aligned horizontal LTR string, use the browser's own scroll bounds
at its endpoints. In the middle, a browser-computed prefix advance can
bring a caret minimally into view only when the full advance corroborates
the input's actual scroll extent. Do not scroll an already-visible caret,
move selection, force every edit to End or scroll another element.
ASCII is the qualified unambiguous prefix geometry; bidi, complex
shaping or incompatible presentation retain their prior behavior.
Chromium's native composition and noncancelable reconciliation keep
their own scroll behavior. Readonly, disabled, reparenting, composing, unfocused and
unchanged-value synchronization cannot invoke this correction. Only an
admitted ordinary single-line text control can invoke it; parked,
password/other input types, composite/extended owner records and
specialized editors retain their original behavior. A bare resize is not a new accepted edit.

## Replay

From the repository root with the [historical compiler](../../docs/blood27.md),
Chromium, Node and Playwright Core:

```sh
scripts/web-blood27.sh "$pin27" --field-horizontal-reveal
node fixtures/field-horizontal-reveal27/browser.cjs "$out"
```

Use the printed evidence directory for `$out`. CHROME, PLAYWRIGHT_MODULE,
WASM_CLANG, WASM_LD and optional EVIDENCE_DIR point to installed tools
and a scratch screenshot destination. The two predecessor sites are
real exact stock and existing opt-in builds. Their matching candidate
sites independently stage the new locked UI profiles, verify every
other compiler/UI input and copied site file is identical, and reuse the
same Wasm. The helper does not synthesize or patch the application
model.

Each renderer replays End→append, a middle-right-edge insertion without
jumping to End, already-visible middle and prefix insertion, focused
overwrite and short text, user-scroll preservation on a nonediting
frame, a second independent owner with different text and appended
glyph, real resize/blur, supported Chromium composition, and the real
public readonly and retired/restored input. Ink comparison allows only
a one-pixel native scroll-rounding alignment. Readiness requires the
predecessor End→append and middle-edge negative to discriminate and
the corrected sites to expose the accepted caret and tail.

Stock .27 predates the corrected composition event binding of the
later Web profiles; its unsupported native preedit behavior is not
qualified here.

## Observed

Pinned Blood .27, macOS arm64, local Chromium Canvas 2D and WebGPU.
The matched stock/current predecessor and successor sites passed all
eight journeys, with the old visibility failures explicitly required.
All pristine controls passed (49/49).

| Accepted edit (50px content except resize) | Stock/current old scrollLeft | Both opt-in successors | Native browser reference |
| --- | ---: | ---: | ---: |
| End + W (max 114) | 102 | 114 | 113 |
| Before last character + W (max 113) | 102 | 106 | 107 |
| Already-visible middle | 0 | 0 | 0 |
| Home + prefix | 0 | 0 | 0 |
| Distinct second owner append (max 86) | 75 | 86 | 86 |
| Edit after widening to 70px | 0 | 94 | 93 |

The original End+W controlled edit advances its model, DOM value and
collapsed caret 24→25 exactly once but leaves its pre-append ink
unchanged. Its same-style native reference reveals the W immediately.
The old best tail-mask difference, allowing one pixel of native
scroll-rounding alignment, is 196 pixels. The corrected difference
is one. Middle before last character is 183 versus zero differing
pixels; the second owner and already-visible prefix/middle matches are
exact. The fixed middle caret does not jump to the rightmost extent.
Ink screenshots hide the blinking caret for deterministic comparison;
the actual DOM selection and measured caret coordinate are logged.

Focused overwrite, identity, selection, deliberate horizontal user
scroll on an unchanged frame, short value, second-owner isolation,
real resize/edit and blur, public readonly value and hidden/restore,
and current-profile real CDP preedit/cancel all passed. The preedit
remains native-owned and unchanged on a nonediting frame. Both
successors preserve the same surrounding layout and scroll containers.
The shared patch adds an explicit type/accepted-owner check, not a
new route or editor implementation. Disabled and specialized-type
rejection are also guarded in source; separate physical platform
IME, bidi, complex text, password and other extended editors are not
qualified by this fixture.

Wasm hashes (same exact bytes on each predecessor/successor pair):

- stock: `7f668de02efd2e23d1161e41ca6273ca348206265f96a59ff587f74d63439bea`
- current: `dd6798f309a1c70fe0bab75b6cd18b8c74905126d26528a38641c17aee5175ea`

The stock successor and current successor differ from their
predecessors only in editor.js, with the original input/owner/renderer
assets verified unchanged. All 264 earlier profile and 101 earlier
patch locks remain identical. The first shared-patch staging attempt
encountered different unchanged context in the composition-enabled
editor; the context-only patch correction produced the exact intended
staged JS on both profiles, and the real JS-only staging helper and
browser replay passed using the original matched Wasm builds.
