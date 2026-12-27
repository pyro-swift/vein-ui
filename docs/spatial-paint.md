# Retained spatial paint (#92)

`NodeKind.Canvas { drawing: SpatialPaint }` is a decorative fixed-size leaf of the normal retained `Tree.commit_nodes` declaration. Its owned values are converted to the pinned Blood static-canvas ABI, not a new renderer or a callback API. Use ordinary Text and Button siblings for accessible labels and actions, with the normal confirmed display receipt. No primitive independently acquires input, selection, or presentation authority.

Coordinates are local logical points; the canvas clips all its marks to its resolved bounds, subject to normal ancestor clipping. Lines, quadratics, cubics and circular arcs use round caps. Triangles precede strokes in Blood's normal draw band; arbitrary interleaving is unsupported. Straight linear-sRGB inks are packed by Blood into premultiplied half precision. Adjacent mesh triangles can explicitly mark their shared edges (`sharp_ab`, `sharp_bc`, `sharp_ca` on both adjoining triangles) for the existing top-left coverage rule. No renderer flag or handle is accepted. The Rect leaf additionally admits Blood's two-stop horizontal/vertical gradient (no rim) and rectangular shadow; both use the ordinary style/quad path.

Admission occurs before a replacement permit is created. Limits are 256 lowered strokes and 128 triangles per canvas; 512 lowered strokes and 256 triangles per declaration, including inactive branches. Each cubic reserves all 16 possible quadratics; its third-difference norm must be <= 6912, within the pinned kernel's documented 0.25 logical-point approximation range (not a physical-pixel or camera-scale warranty). Point magnitude, radius and extents are bounded at 1 million logical points, widths at 4096. Arc angles and their nonzero sweep are bounded to one revolution. Rect shadow blur is positive and <=256 points, vertical offset magnitude <=256; all colors and shadow alpha are finite normalized channels. Degenerate primitives, unsupported canvas layout/style, over-budget or invalid material values invalidate the whole declaration. Transparent and fully clipped marks may be intentionally culled; capacity is reserved before culling. This gate does not promise new shaping, arbitrary paths, fill rules, stroke joins, camera transforms, animation or pointer capture.

Run `scripts/spatial-paint.sh /path/to/Blood-v0.0.22-pin [--build-only]` on an arm64 Mac. The gate stages exact pinned source, records source hashes, exercises retained identity, framework and keyed collection regressions, then builds a disposable helper that owns an offscreen Window and its Tree. The native lane checks opaque BGRA red and blue interiors (channel tolerance 2), stroke-over-triangle order, bounds clipping, gradient direction, and 50% translucent red mesh interior/shared diagonal (linear premultiplied red encoded to sRGB 188 ±2, alpha 128 ±2, relative RGB seam tolerance 3). It confirms Headless readback cannot create displayed authority. Native availability may be blocked at exit 10. No physical display or Windows/Linux GPU or Web claim: the existing Web envelope rejects the added planes until #95. The separate #71 Web integration gate, dynamic camera and hit testing (#93–94), broader vector authoring, and cross-backend qualification remain outside this gate.

## Bounded straight-run planning (#145)

`project_polylines` is an owned geometry/cost seam, not a new renderer or
Tree commit capability. It preflights at most 24 paths of 64 local point
slots each, with explicit optional-point gaps and strictly opaque straight
ink. It preserves each adjacent pair, stroke order and round-cap legacy
semantics by lowering to one existing `SpatialPaint` per path. Empty or
single-point runs emit no stroke; invalid point/ink, consecutive duplicate
coordinates, oversized path or legacy budget reject the whole plan before
lowered drawing allocation. No interpolation or extrema decimation.

The maximum 1,512 new edges plus at most 512 legacy strokes fit the candidate
2,048-instance/128 KiB packet ceiling (64-byte `StrokeInst`). Counts are
conservative before clipping and report instance payload, not resident or
allocation totals. The generic Tree still enforces its existing 512-stroke,
256-triangle cap and per-canvas limits. `within_legacy_cap` only describes
the plan's stroke count; it does not authorize a commit or imply backend
support for every other leaf. The 21×60 proof (16 core histories plus five
sidebar traces) has 1,239 edges before grid; with 64 existing strokes its
cost is 1,303 instances / 83,392 bytes, intentionally rejected by the
ordinary Tree. No >512 frame can be submitted through this new seam.

The generic pinned `Backend` trait exposes projection ownership, not an
attested native packet/storage-capacity capability. DX12 and Linux WGPU
buffers have an existing 4,096-instance capacity, but that is not a proof
for CPU, Web or every backend, nor that the native resource budget passes.
A future explicit host-gated admission must validate that capacity at the
actual receiving path and preserve atomic refusal; do not expose it merely
as a caller-selected global limit. This slice does not modify the canonical
Windows CPU patch or default renderer. Translucent joins, area fill and
actual native pixel/AA/CPU and resource budgets remain separate; no cache
or runtime performance claim. The existing spatial-paint gate now includes
the portable polyline regressions.

Reference mechanisms: Rune's [consecutive finite runs](https://github.com/anomalyco/rune/blob/fe9b5cfd5409a32d66958d3ecad4645197ae2c75/crates/rune-kit-core/src/chart/line.rs#L245-L255)
and [bounded non-overlapping stroke expansion](https://github.com/anomalyco/rune/blob/fe9b5cfd5409a32d66958d3ecad4645197ae2c75/crates/rune-shape/src/stroke.rs#L260-L286),
GPUI Kit's [origin-aware path cache](https://github.com/longbridge/gpui-kit/blob/v1.1.0/crates/base/src/plot/path_cache.rs#L22-L43).
