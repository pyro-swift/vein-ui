# Measured single-line Tree commits on Blood 0.0.26

Use [the portable API](../engine/measured_lines.blood) when the owner has
a synchronous measurement source for the same faces and sizes as
its renderer. The engine imports no window, font manager or component
library. The [native test](../fixtures/font-roles26/tree_tests.blood) shows
the complete call sequence on an isolated headless Metal window.

1. Validate a declaration with `Tree.prepare_nodes`. Move its permit into
   `Tree.plan_lines` with the current font registration revision. The plan
   owns the permit until acceptance or cancellation.
2. Read `LinePlan.next()` and synchronously measure the exact text with
   the returned face and effective point size. Accessibility scaling is
   already included. Return zero advance for an empty metrics probe.
   Supply real ascent, descent, leading and cap height for every probe.
   On an unsupported face or unavailable measurement, cancel the plan.
3. Call `record` once per request. It advances the cursor. A false return
   invalidates the whole plan. The owner must cancel or consume the plan
   even on error. Keep the renderer, backing and font registration stable
   throughout the transaction.
4. Move the completed plan into `Tree.accept_lines` with the same backend
   and the latest font registration revision. This uses ordinary Tree
   acceptance and prepared text authority. It makes no presentation claim.
   Render the packet using its own prepared stamp and resolve its text
   before submitting it to the backend.

With a Blood 0.0.26 paint window, add [vein_window_lines](../window_lines/package.blood)
to the workspace and caller dependencies. After step 1, delegate steps 2–4
to the synchronous [window adapter](../window_lines/window.blood).

```blood
let plan=tree.plan_shaped_lines(move permit,profile,window.host_text().fontset_rev)?
vein_window_lines.commit(mut tree,mut window,move plan)?
```

Use the window that registered the profile. A revision alone cannot
identify a window. The adapter consumes the plan on every exit. Missing
metrics or zero advance for nonempty text returns `Unsupported`. Invalid
measurements return `InvalidMetrics`. A closed window or stale acceptance
returns `Stale`. Present the prepared frame separately. This optional
package leaves the qualified 0.0.22 sessions unchanged.

Plans are single-use. A stale window, model revision, changed environment,
backing generation, pending resize or changed font revision prevents
acceptance. No table survives the commit. Owners must remeasure for a
new declaration and use an appropriate measured text system for subsequent
independent layout steps. The API trusts the adapter to use the correct
backend and supply the requested values in order.

The default measured path accepts at most 512 fixed-height, printable ASCII labels
of up to 512 bytes each, with at most 4096 probe attempts and 512 distinct
text/size/face keys, including words, spaces and empty metric probes.
Hug width uses the measured whole line. Size must be at least 6 pt and
representable in 1/64 pt after scaling. A height that can trigger native
wrapping, flows on labels, fields and other unsupported requests fail
before model mutation. Vertical metrics must remain consistent for each
face and size. Nonfinite values, nonpositive label widths and derived
line heights or widths above one million points are rejected. The host
must decline a role it cannot render faithfully.

## Registered roles

The adapter registers each verified local file on its own window. Only
after all registrations succeed, call `Tree.line_profile` with that window's
current font revision and up to seven `LineFace` records. A record carries
a nonzero artifact ID in the owner's manifest, a unique slot at or above
`ui.FACE_USER`, an explicit node role and its actual weight. The engine
rejects duplicate roles, duplicate slots and wrong weights. The adapter
remains responsible for file verification and renderer capability, including
monospace or tabular features. A registration failure must abort the profile.

Use `Tree.plan_registered_lines` in step 1. The profile belongs to one Tree
and one font revision. Missing explicit roles fail with `Unsupported`.
Unstyled text retains the stock face. Binding walks ordinary children and
responsive alternatives before collecting measurements. The resolved slot
is carried through draw and encoding. A stale plan or profile must be
discarded on any rebind, including one that restores a system face. Keep
registrations alive through packet submission and retire them on owner
close. No automatic global registration occurs.

## Shaped UTF-8 labels

Use `Tree.plan_shaped_lines` only with a registered profile and an adapter
that shapes and paints the same UTF-8 input, including any fallback. Ordinary
and unstyled spans keep the ASCII restriction. The byte and probe budgets
are unchanged. C0 and C1 controls, line and paragraph separators, invalid
UTF-8 and a space joined to another scalar in a grapheme are refused.
This prevents the layout engine's space-delimited intrinsic probes from
splitting a cluster. Each non-ASCII label is measured as a whole, and
min-content probes preserve the original word bytes.

The semantic snapshot captures the original role, flags, position, count
and UTF-8 label and value ranges at prepare time. While another frame is
pending, queries use the confirmed snapshot's own bytes. They do not parse
role names, commas or state suffixes from user text. The portable test uses
a field with role-like punctuation to exercise this boundary. Field editing
and measurement remain outside the shaped line API.

## Verification

Run `scripts/measured-lines26.sh <pin26> --portable` for the environment
suite. On arm64 macOS omit the flag to include the native test. The gate covers synthetic rejection cases and 32 stock Tree commits. Equal-length labels with different glyphs
exercise the same key across changes. Width is checked against the host
and the encoded run, the resolved prepared bytes must equal the source,
and offscreen readback must show ink. The offscreen timing value never
confirms presentation.

The registered test repeats
the 32 stock commits alongside 32 registered commits using the same keys,
sizes and scales. Slot 16 selects Figtree 400 (artifact 1), 17 Instrument
Sans 500 (artifact 2), 18 IBM Plex Mono 400 (artifact 3) and 19 Figtree
700 (artifact 1). Equal-length labels must have distinct advances on
proportional faces and equal advances on mono. A failed registration
between measurement and acceptance must leave the model revision intact.
This evidence does not qualify editable Field typography, paragraphs,
other native renderers or physical scanout.


The shaped test includes
the previous 64 cases plus 128 additional commits on the registered slots.
Chinese, Hebrew, a ZWJ emoji and a decomposed accented letter each run
alone and with a numeric suffix. Across both densities and both font scales
the check compares semantic text, run bytes, layout and encoded width, face
and point size. It requires visible ink inside the logical box with one
physical pixel of edge tolerance. It cannot prove a particular fallback
glyph shape or actual screen-reader speech.

## Linux file profiles

Run `scripts/measured-lines26.sh <pin26> --linux` for the isolated
Linux comparison. The stage
checks both FreeType caches against the requested weight. A positive
advance from a missing glyph is insufficient for acceptance. When
fallback fails, the adapter must cancel the plan on a rejected nonempty
measurement. Direct drawing outside this contract has no such guarantee.
The qualified default native pin remains unchanged.
