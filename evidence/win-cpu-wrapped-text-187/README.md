# Windows CPU wrapped plain-text qualification

Refs #187 and #124. This qualifies the existing bounded CPU text path only.

## Frozen inputs

- Vein candidate: `f7c554fdf5585a6077d547f456d43ebb73abf111`
- Blood source: `0d07ddcf89721ce27cff19f8a346029fc0f28937`
- CPU tracer patch SHA-256: `b06531d192abc37cd905c361dd08babe0db25b5ab57f43b5c1fb46db02d5a9c1`
- Identical native regression fixture SHA-256: `21942624652aec8f69307310af6b91d60ca9db55e3801aa16ec8c4613a78987b`

## Native Windows result

The same fixture was compiled against the prior CPU renderer (082fa94) and the candidate using strict C23 diagnostics.

| Run | Binary SHA-256 | Observed outcome |
| --- | --- | --- |
| RED | `a69fbeff4f45f570eb59609575378963a4b2058484279e88b28fe6211ff736bf` | Assertion `paint(c,text,a)==UI_CPU_PACKET_ACCEPTED` at line 148; native exit 3221226505 |
| GREEN | `bc9075e332d9f2b11fde8294ca87eb852ead39362f0f74b1f48fe8d5ab1be693` | Exit 0; empty stderr; `WIN_CPU_STRICT_TEXT_OK` |

Each wrapped packet matched the independently positioned two-line oracle byte for byte.

| Scale | Upper/lower non-background pixels |
| --- | ---: |
| 1.0x | 234 / 234 |
| 1.25x | 327 / 327 |
| 2.0x | 700 / 700 |
| 2.0x narrow | 168 / 168 |

The native run also passes prior fractional clipping, ellipsis, CJK fallback and atomic refusal checks, and the new omitted nonblank fallback and small-font refusal cases.

The exact five before and seven after source anchors passed. Portable resize checks and 1,536 raster-equivalence frames (512 each at 1x, 1.25x and 2x) passed. Independent scoped source review: GO.

## Boundary

This fixture does not create a window or use a product process. Live resize scheduling, actual product resize, broad text parity, and release qualification remain separate work. No hosted CI was run.
