# Owned nested declarations (#49)

Compose raw primitives without a private View callback or renderer handle.
Existing users can keep the Group API: it converts to the very same Node
declaration, preserves its IDs and 100×30 row/34-point field sizing, and seals
the resulting owned value through the existing linear Permit.

```blood
let tree = vein_ui_engine.Tree.open(64, 320.0, 200.0)
defer vein_ui_engine.Tree.close(move tree)
let shell = ui.FakeShell {}
let desired = [
    vein_ui_engine.Node { key: "panel", kind: .Column, children: [
        vein_ui_engine.Node { key: "heading", kind: .Text { label: "Status" } },
        vein_ui_engine.Node { key: "footer", kind: .Row, children: [
            vein_ui_engine.Node { key: "swatch", kind: .Rect,
                layout: ui.Box.fixed(20.0, 30.0),
                paint: vein_ui_engine.NodePaint { bg: .Some(ui.Color { r: 0.1, g: 0.3, b: 0.8, a: 1.0 }) } },
            vein_ui_engine.Node { key: "go", kind: .Button { label: "Go", action: 11u64 },
                layout: ui.Box.fixed(70.0, 30.0) }
        ] }
    ] }
]
let permit = tree.prepare_nodes(tree.revision(), move desired)?
tree.accept(move permit, mut shell, ui.OutlineText {})?
let go = vein_ui_engine.group_id("panel").child("footer").child("go")
```

`commit_nodes` is prepare+accept. Do not construct Root IDs yourself; the same
hidden root and content container remain reserved. Descendant identity is the
full path of named keys. Node kinds are explicit: Row/Column/Stack own ordered
children; Text/Rect/Button/Field are leaves. Button is an action token and
enabled flag, Field is a single-line owned value updated only through the
existing admitted edit/input seam, Rect is decorative. Automatic Blood
text/button/field semantics are used; arbitrary native roles and relationships
are later work (#53 and native #13–15). Same-key/same-parent updates and sibling
reorders retain owner; reparenting changes identity and removes the old route,
and a subsequently reintroduced actionable path remounts with a new owner
generation. Carry state explicitly across remounts if that is desired. A
consumer changing the semantic meaning of a key should also change that key.

## Layout and safety

- Row/Column/Stack and Rect use existing `ui.Box` layout fields. Text/Button/Field
  expose their upstream leaf box size and padding only; min/max, gap, nondefault
  align/justify/snap and descendant clipping on these leaves are rejected rather
  than ignored. The separate constraint work (#50) extends this seam.
- `NodePaint` accepts explicit linear SDR colors, corner radius, motion and
  descendant clip. It carries style values, never an allocated StyleId. Frame-local
  style handles in `layout.style` are rejected. Colors are finite components in
  [0,1], point values finite in [0,1,000,000], and contradictory nonzero bounds
  invalid. Leaf padding is interned as a style; container padding stays a Box
  override. Fixed/Fill/Hug still mean exactly the pinned Blood semantics.
- Owned children cannot reference an ancestor or alias a retained Scene.
  The compile-negative test requires a self-child construction to fail before
  execution. Preparation rejects empty keys; duplicate/colliding full-path IDs
  including ancestors and reserved roots; children on leaves; invalid metrics;
  multiline fields; more than 16,384 nodes, depth over 64, or more than 16 MiB
  cumulative key/label/value UTF-8 bytes. The budgets apply to submitted
  descriptions, not arbitrary external allocation or user input. The pinned
  ID hash is not assumed collision-free (e.g. repeated ancestor names); a
  detected collision is a duplicate, not an alias. This includes consecutive
  declarations: a shared numeric ID must have the exact same local key and
  parent at each ancestor, or prepare rejects it as Duplicate. The guard builds
  a transient index of the current admitted declaration (bounded by its node
  and key-byte budgets); it retains no historical key registry. Removing a
  path in a separate accepted declaration retires the old owner before any
  colliding path can remount with a fresh generation, even if the old display
  receipt has not yet settled. A saved route cannot restore focus or dispatch
  an action to the new owner.
- Rejected declarations do not mutate revision, live geometry, semantics,
  prepared/presented routes or backend counters. The Permit binds exact window
  lifetime and expected model revision; stale/foreign permits fail before
  mutation. Admitted field value edits invalidate previously prepared permits.
- One recursive deterministic lowering emits into the existing retained
  Blood Scene, whose actual ownership and route machinery remains authoritative.
  No alternate tree projection, layout engine or state/callback runtime.

## Evidence

Run `scripts/identity.sh <Blood-v0.0.22-pin>`. The native-compiled local
FakeShell + OutlineText replay is a deterministic logical witness of mixed
geometry, actions, keyed reorder and resize, field edit, invalid input rejection
and legacy compatibility. It does **not** qualify real display receipts,
pixels, native IME/accessibility, or hardware. See #6/#7/#13/#27 and subsequent
framework tickets for those independent gates.

## Exact interaction paint (#177, first portable slice)

`NodePaint.hover_bg` is an optional direct linear SDR color with straight
alpha. It replaces the fill only while an existing, admitted control in the
node's own subtree is hovered, independent of keyboard focus. It adds no hit
route or keyboard stop. Direct hover and `hover_role` are mutually exclusive.
Disabled controls and selected semantic options keep their declared base;
for application-owned expanded or selected rows, omit the hover color if
that state should take precedence. Children with opaque fills can obscure
the parent fill; use transparent base fills where parent chrome is intended.
A row that is already a confirmed FocusRegion can use the same paint for
its entire area, including empty trailing cells and noninteractive text.
It needs no additional owner, action or keyboard stop. The portable fixture
routes pointer movement through that row's existing owner, checks the actual
paint packet and clears hover outside its clip without changing focus.
A wholly passive area without an admitted control does not synthesize hover
just because its rectangle contains the pointer.

`NodePaint.focus_ring = .Some(FocusRingPaint { color, width, offset })`
configures an existing Button, Field, or explicit FocusRegion. Width is
0.5–8 logical points; offset is 0–16 points from the control to the inner
edge. The default is unchanged (1.5 points, 2-point gap, theme ink at 80%).
Both the body and outline inherit the normal clip, stacking and corner
geometry. No alternate paint or input route is introduced.

The portable identity replay exercises the actual common GPU packet: straight
alpha is premultiplied once, the custom ring has the configured geometry and
ancestor clip, hover and focus remain distinct, and malformed declarations,
unconfirmed/stale/foreign stamps, disabled and replaced owners fail closed.
This does not qualify physical host display, native input, browser pointer
focus overlay parity or assistive technology. A passive whole-row hover hit
without a current descendant control remains outside this slice.

### AppKit interaction receipt replay

Use `scripts/run-mac-onscreen-gates.sh <pin22> --interaction` on macOS
arm64. The [native consumer](../fixtures/mac-inspector/interaction.blood)
uses the qualified frozen engine and an owned window. It checks the
encoded half-alpha red ancestor fill and clipped two-point green ring
with one-point gap against each matching display receipt. The
[recorded run](../evidence/mac-interaction-177/interaction.txt) has
two startup drops and five confirmed frames covering neutral, descendant
hover, simultaneous focus and hover, focus after pointer exit, and
disabled. Unconfirmed and stale moves cannot advance the trace.
These are synthetic input and submitted quad checks. They do not sample
onscreen pixels or validate an assistive technology client.
