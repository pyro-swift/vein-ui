# Retire orphaned portal focus (Blood .27, #302)

The [earlier panel probe](../panel27/README.md) demonstrates correct
intrinsic height and a separate direct View focus defect. This opt-in
routing change retires focus only when a hidden anchored subtree has
actually lost its anchor declaration. A nesting chain can transfer that
loss to a descendant portal: its anchor is present in the declaration
but belongs to the orphaned subtree. Follow the existing preorder
ownership relation backwards, bounded by the 32 admitted anchor markers.
An unrelated control, mere transparency or clipping does not establish
missing ownership.

The existing focus-occlusion decision clears focus using Blood's
ordinary state retirement path. No new component behavior, key handler,
presentation path or browser host module is introduced. A returning key
requires new focus. Old displayed picks are still rejected by the
existing authority path.

The two qualified leaves are:

- `mac-orphan-portal-focus` from `mac-field-focus`.
- `web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus`
  from the ordinary `web-hover-focus-choices-lifecycle-popup-nav` leaf.

They add one native .27 patch, preserving all 71 preceding profile
definitions and patch hashes, without touching the .26 layout patch or
its .27 rebase (#356). Roll back by using the corresponding original
profile and rebuilding. Font-capable Web leaves are not included.

## Replay

Use the [verified .27 release and source](../../docs/blood27.md), Metal
access, a local Chrome executable and Playwright module.

```sh
scripts/web-blood27.sh "$pin27" --orphan-focus
# Set out to the printed evidence directory.
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" node fixtures/orphan-focus27/browser.cjs "$out"
# To replay only the native parent/child pair:
scripts/web-blood27.sh "$pin27" --orphan-focus-mac
```

A common scene keeps the popup declaration alive across a viewport resize
400 → 200 → 400 while its trigger disappears and returns. The inner popup
is anchored to a control in the outer popup. Each native profile tests
direct focus, descendant focus and an unrelated sibling, along with the
normal Escape and outside dismissal helper. The native parent explicitly
asserts the historical negative outcome; the candidate asserts safe
retirement and fresh focus activation. The browser uses the real startup
and accepted-state lifecycle rather than a mock routing loop, observing
the engine focus and model through that lifecycle.

## Recorded results

Blood 0.0.27, source `635fdfc3b31d20361847ba01d5da6d3fd8193937`,
macOS 26.5.2 arm64, native offscreen Metal 1× and Chrome
159.0.8154.113 headless (Canvas 2D and WebGPU).

| Native owner | Parent hidden / returned focus | Parent bare Enter | Candidate hidden / returned focus | Candidate bare Enter |
|---|---|---:|---|---:|
| Direct popup action | action / action | 1 | none / none | 0 |
| Nested popup action | descendant / descendant | 1 | none / none | 0 |
| Unrelated sibling | sibling / sibling | 1 | sibling / sibling | 1 |

Old picks were rejected after return even on the parent; the bug was
the surviving focus, not pick admission. After explicit new focus the
candidate activated each returned action exactly once. Escape and the
existing explicit outside request closed the popup and restored its
surviving trigger on both lanes.

Both browser backends witnessed the parent retaining the stale engine
focus in the accepted state through disappearance and return. The DOM
masked the bare Enter (no unwanted activation was observed in these
browser runs). The candidate published zero focus for both missing and
returned owners, accepted no bare Enter, accepted exactly one action
after explicit refocus, and preserved sibling focus and activation.
Escape and pointer reopening worked in the actual host. Outside close
was verified through the native `dismiss_outside_with` entry, not an
unqualified claim about every browser caller's outside dispatch.

49/49 untouched prerequisite controls, 2/2 native parent and 2/2
candidate tests, 12 browser replays (six per backend), 7/7 invariants.
Both Web builds link with **zero imports** and all JS modules and shader
are byte-identical across parent and candidate.

| Artifact | SHA-256 |
|---|---|
| Mac parent (field/focus) UI | `d4e42757ee053aef036fa335cec9f15e1bfe4573b4f32f9bc9205fe8e41f8bb4` |
| Mac candidate UI | `99559953ace7b23e153daad9a463a3a63b07446ffc2eb0d4e2f6cc08a3aea96f` |
| Web candidate UI | `fae37c20957febd5c81d8a4dc7ee65e643b22e7467b203c2ca45c33dffb6157b` |
| Parent Wasm | `bc5d9102d5648d755b117556720be881da81071ad43e3e902c12af3e47fd740f` |
| Candidate Wasm | `18bdd41f27504fd743e5c95a5d3f98d790a01d56ec5261eeab5ebc252cfa6944` |

The first native replay at `010bbf2` used plain `mac` (then-candidate
digest `7ad6d5e701400a4cc4aaecf34b7fe0e336cbb9cad374af3c3f3c941f656e4958`).
The native leaf now uses the existing field/focus parent to preserve its
already qualified behavior. The Web replay and hashes above are unchanged;
only the Mac parent/child pair was rerun. This does not certify new field
or IME behavior.

Scope: no changes to intrinsic layout, native font resolution or
component sizing. No real device keyboard/IME session, native onscreen
delivery, accessibility daemon or installed font-profile variant is
qualified here. The independent retained Tree witness stays unchanged.
