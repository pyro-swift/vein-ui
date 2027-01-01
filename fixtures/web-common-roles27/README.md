# Common roles on ordinary and registered-font Web

Use one declaration and measured preview source with either opt-in profile:

| Profile | Exact predecessor |
|---|---|
| `web-common-roles` | `web-hover-focus-choices-lifecycle-popup-nav-orphan-portal-focus-tab-exit-select-only-inline-anchor-hug-draw-measure` |
| `web-font-common-roles` | `web-font-hover-focus-choices-lifecycle-draw-measure` |

Both provide the shared multiple-list, select-only and field declarations,
accepted popup navigation and partial field reveal. The ordinary leaf
combines the existing inline panel and measured path with field semantics
and partial reveal. The font leaf also applies the same popup, orphan,
Tab exit and inline panel patches. Its two semantic host patches need
context-only rebases around the existing registered-font run override
and import. Staging verifies both source and transformed patch hashes
and the complete profile digests. All 92 previous profiles and hashes
remain unchanged.

The same [View and preview binder](view.blood) declares the roles and
forwards `read_surface_semantic_owners` and
`read_surface_field_owners`. Both independent planes are optional;
they do not add controls or focus authority. The app uses the existing
measured Surface entry point and exactly the original two text imports.
The registered host selects Figtree through explicit startup registration;
the ordinary host uses a system face. To roll back, rebuild using the
exact predecessor in the table and omit declarations and binders not
supported by that predecessor.

## Replay

```sh
CHROME="$chrome" PLAYWRIGHT_MODULE="$playwright" \
  scripts/web-common-roles27.sh "$pin"
```

The runner builds both profiles from the
[Blood 0.0.27 pin](../../docs/blood27.md) in its own private temporary
directory and retires it on exit. An optional second argument names a
new directory for the two compiled Web pages only. No toolchain or
compiler database is retained.

## Recorded result

Mac arm64, Chrome 159.0.8154.113: 12/12 actual browser journeys.
Both profiles and both backends (Canvas 2D and WebGPU) checked the same
field and choice declarations at 358 and 700 CSS pixels, plus a separate
partially visible editor at 358.

| Actual painted 13px medium face | Draw width | Hug width | Canvas reference |
|---|---:|---:|---:|
| System UI | 81.77 | 81.77 | 81.7700195 |
| Registered Figtree 500, loaded | 79.8305 | 79.8305 | 79.8305054 |

The accepted field retained its input and changed hint/error feedback
to status. The select-only trigger exposed a real expanded list
relationship; two independent options could be checked together.
Both Tab directions dismissed the popup and restored the expected
neighbor focus without picking another option. In the scroll-only
scene the partially visible editor grew from a clipped 20px to
32px at y148 on focus. Manual wheel scrolling clipped it again without
a snap back; activating it anew revealed it. A wholly clipped editor
had no DOM control.

Both measured builds produced byte-identical Wasm
`7c08b97236c44205332c89b38f40ea9b8d3f3ca7cab556ca52636473a7c1abdb`.
The ordinary host modules and shader match the earlier field-owner
qualification byte for byte. The registered-font renderer unit test,
pristine 49/49 and invariants 7/7 passed. These are browser projection
and input tests on this pin, not physical screen-reader, IME, actual
mobile device, native renderer or arbitrary font parity qualification.
