# Keyed collections (portable retained contract)

Vein reuses Blood's `VList` (two Fenwick trees), `ListAt` and
`View.open_list`. A keyed collection stores one owned record vector and
key-to-index map plus the existing positional list state. It does not create
another Scene, layout solver, scrolling widget renderer, or accessibility
authority. Logical test evidence is not physical display or native a11y.

- `KeyedList.open(records, width, view, overscan)` admits at most 100,000
  nonzero unique numeric keys, total 8 MiB of labels/details, 512 bytes
  per cell, row estimates 8–4096 pt, viewport 8–4096 pt and overscan ≤256
  pt. This bounds declared windows, including one decorative sticky copy.
  The list layout is fixed-size logical points; caller updates layout
  constraints explicitly by `change_layout`. A `KeyedList` is linear: a
  successful open must be consumed by `KeyedList.close(move l)` (normally
  deferred alongside the owning Tree). This prevents duplicating confirmed
  pending requests by clone/copy.
- `scroll_delta(dy)` advances the existing Fenwick list; returns only the
  same-direction unconsumed residual for the caller to forward to an enclosing
  Scroll at that pointer. It never globally captures wheel traffic. Horizontal
  OS pointer/scroll parity remains #12. Invalid nonfinite input is ignored.
- `replace(rows)` validates all records before changing the model, rebuilds
  the index and existing VList once in O(N), reuses measured heights for
  equivalent records, and holds key + within-row offset. If anchor disappeared,
  choose the same ordinal in the replacement (or the last surviving row),
  within 0; clamp at the content end. If measurement shrinks anchor below
  within-row offset, clamp within the same key to its last 1/64pt unit.
  Selection is a stable key, cleared only when removed or non-selectable.
- `change_layout(width, view, font_epoch)` resets estimates when width/epoch
  differs, keeps the keyed anchor, and then measures only realized rows.
  Only a logical update may rebuild the O(N) height/index storage; scroll,
  declaration and measurement on a frame use the VList's existing O(log N)
  seek and O(visible+overscan) rows. No record-wide text measure per frame.
- `commit` mounts one collection at a canonical root; `commit_with` takes
  surrounding ordinary root nodes and portals. `commit_under` inserts the
  collection itself under an explicit ordinary Row/Column/Stack/Scroll
  declaration path (up to 32 levels). Conditional and portal ancestor paths
  are excluded because their visibility/ownership is dynamic.
  `node()` can also be embedded as a raw typed declaration for layout only;
  it does not bind dispatch authority. This API covers one managed collection
  per bound Tree/path; multiple independent lists can use different consumer
  trees or raw declarations with distinct scopes. The typed list validates
  ListAt ranges, declared count, child count and sticky index before admission.
- `measure(tree)` is permitted only after the generated frame is confirmed
  for the exact Tree/window/model revision; it reads the actual presented
  logical rects of the previously declared row keys, applies bounded measured
  heights via the VList, and invalidates the binding if changed. Call
  `needs_commit()` to schedule another ordinary commit rather than spin
  layout internally. Sticky copies are measured only when their in-flow row
  is not also declared. Body and sticky header split the same 240pt-style
  width ratio; the upstream list clips the header and body. This is a small
  two-cell fixture, not implementation of a full data-grid component.
- `request(key, Focus|Activate)` and `request_step(from, forward)` scroll
  the stable target into realization (skip header records, no edge wrap).
  The caller commits and confirms an actual receipt; `complete_request(tree)`
  verifies current revision, owning window, exact current Pick, list viewport
  and pinned-header occlusion before invoking the existing focus/semantic route.
  Dropped, stale, hidden, foreign or unmounted controls can't complete. A new
  request supersedes the old one (even if invalid); explicit cancellation,
  scrolling, replacement and layout changes cancel the pending request.
  Selection remains a chosen key rather than a recycled positional index.
  Unsupported native semantic actions are still unsupported (#13–15, #56).
- A table/list consumer may use `request_boundary(end)` for Home/End and
  `request_page(from, forward)` for PageUp/PageDown. Pass the current
  confirmed `focused_key(tree)` on keyboard input; these methods choose
  a stable logical key and schedule exactly the existing deferred Focus
  request, not activation. Page distance is the current viewport height
  over existing row estimates/measurements, clamped to selectable endpoints;
  headers are skipped and edges never wrap. Header-prefix counts and binary
  search reuse the current Fenwick storage (O(log² N), no full row mounting,
  no additional record-wide index). `clear_selection()` cancels any pending
  action, clears the chosen key and invalidates the bound revision when the
  displayed selection changed. This is an independent keyboard primitive
  for #144, not a five-column Table/TreeGrid, a single-tab-stop policy or
  a native accessibility/gauge qualification.

## Frame test and evidence

Run `scripts/keyed-collection.sh <pinned Blood release/source directory>`.
It stages and checks the five existing upstream patches, including environment,
without a new Blood patch, compiles the public retained fixture, regresses the existing
portable engine/ABI tests, rejects isolated clone/copy/unclosed programs at
compile time, and builds an executable benchmark using FakeShell
only (no native window, hardware or user data).

The deterministic workload uses 100,000 records; repeated scroll and jumps
span the first 10,000 variable estimate rows, 64 frames, 320 pt viewport,
80 pt overscan. Report measured realized slots, actual projected hits,
measure count, logical commits and FakeShell frames, timings, cumulative
allocation bytes/count and child peak RSS. No tuning against invented target.
These figures describe this local pinned logical fixture, not GPU, real
hardware, OS input-to-present latency or native resource budgets.

### Consumer-owned visible cells (#144)

`KeyedList.commit_cells(tree, roots, parent_path, compose, backend, text)`
uses the same bounded list, keyed anchor, selection, measurement and exact
deferred route as the default two-cell fixture. The one-shot `compose`
function receives the current `ListRecord`, logical list width, selected
flag and sticky flag and returns owned child Nodes. It runs once per
realized slot (including any pinned section header), never for all records
and is not retained by the engine. A caller chooses column widths,
nested cell layouts, labels, and any supplementary actions.

The engine keeps the canonical keyed Row wrapper. A selectable record
must expose its primary direct child as Button `"label"` with an action
equal to its stable record key, so a deferred request cannot silently
retarget. Section headers and their pinned copies cannot contain Button,
Field, FocusRegion, Scroll, VirtualList or Portal descendants. Put sortable headers in ordinary
consumer-owned nodes outside the virtual list. Empty parent path appends
the list at the root; a nonempty ordinary container path supports a
consumer-owned sequential FocusRegion around the list.

The pinned portable fixture uses 100,000 independent warehouse bins and
three columns, including a nested cell. It verifies <=32 realized slots,
bounded projected hits/runs/quads, shared sticky column geometry, selection
and exact requests through dropped-frame rejection and resize, nested
single-tab-stop traversal, and atomic refusal of forged primary actions
and actionable header subtrees. This proves generic composition with
ordinary engine APIs; exact native grid/tree-grid semantic roles, physical
accessibility, actual on-screen scroll/resize latency, and the full #144
five-column consumer/gauge qualification remain separate.

### Native five-column consumer

`fixtures/mac-inspector/table_tracer.blood` composes a table from ordinary
Vein nodes. Its columns, data, sort, disclosure and selection policies are
fixture code, not a second Table API. An optional `Node.grid` describes
logical one-based coordinates, column sort and expandable rows. Vein exposes
these only on the semantic node for the corresponding presented stamp.
A `FocusRegion` can opt into Home/End and PageUp/PageDown actions; the
consumer chooses stable keyed destinations.

See the [local native gate and its open 1 Hz blocker](../evidence/native-task-table-144/README.md).
This is a semantic snapshot test, not an operating-system accessibility bridge.
