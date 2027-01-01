# Draw-time browser measurements (#362)

The optional `web-font-hover-focus-choices-lifecycle-draw-measure` profile
extends the corresponding lifecycle profile without modifying the browser
host, imports, stock defaults or existing profile locks. Roll back by
staging its parent and rebuilding the consumer. This only applies to the
already-measured browser path.

`Scene.step_probe_with` now binds the same host probe for the existing
draw measurement cache as it does for intrinsic layout. It uses the native
bounded resolution and retry path (4 draw passes, 256 queued misses, 1024
cached entries, 64 KiB byte budget and 4096-byte individual query limit).
Callers must make draw a repeatable declaration, just as on native.
Per-window font registrations precede startup and are immutable for that
mount. The cache keys include size, face, features and string. No new
font-selection mechanism or system-wide font installation is introduced.

The bridge already rejects unavailable or invalid nonempty measurements.
Failures trap through the existing surface retirement path; they must not
publish speculative membership or new accepted state. The existing
native cache fallback and capacity semantics are unchanged. This does not
make arbitrary inputs beyond those bounds host-measured, or add support for
previously unsupported font features.

## Replay

From the repository root, supply the historical 0.0.27 release and source
[as documented](../../docs/blood27.md), CHROME and PLAYWRIGHT_MODULE.

```sh
scripts/web-blood27.sh "$pin27" --draw-measure
node fixtures/draw-measure27/browser.cjs "$out"
```

The gate compares identical host assets and a shared scene across the old
and new profiles. A third compile checks that the original zero-import
path still links with the new staged package. Browser runs use the
registered Figtree bytes and two system roles at 13 logical units.
The two direct layout paths are compared against the observed CSS font in
each browser; the original fallback must still be visible at 216.
Resize and click exercises change the available width, content and face;
a draw-only width query is repeated in the same declaration and revisited
after a role change to check its cache. A blocked font request prevents
any initial paint, and a synthetic thrown draw-only query prevents the
changed state from being published. No renderer modification or wider
cross-host pixel parity is claimed.

## Recorded result

Blood source `635fdfc3b31d20361847ba01d5da6d3fd8193937`, compiler
0.0.27, macOS arm64 26.5.2, Chrome 159.0.8154.113, logical and backing scale
1×. Both browser backends passed 256 pair observations in total.

| Figtree 500, viewport 216 | Button widths | Pair total with gap and outer padding | Row y positions |
|---|---:|---:|---:|
| Parent, draw | 104.4 / 104.4 | 228.8 | 228 / 256 |
| Parent, Hug | 97.8305 / 91.2334 | 209.0639 | 280 / 280 |
| Candidate, draw | 97.8305 / 91.2334 | 209.0639 | 144 / 144 |
| Candidate, Hug | 97.8305 / 91.2334 | 209.0639 | 168 / 168 |

The candidate's explicit widths and row decisions matched Hug in all
observations, including the new wider label and switched registered face.
The query-only A and B each reached the browser exactly once on each
backend, across six accepted snapshots (including resize and returning to
the original content/role). Parent draw never made either query. Both
failure replays retained published state `[0]` and did not paint the changed
label. Both startup gates observed zero paint, draw query or published
state before the font response. The synthetic failure exercises the
measurement exception path, not every invalid numeric response or cache
saturation path.

Pristine controls 49/49, repository invariants 7/7. Measured builds retain
exactly the original two Wasm imports; the legacy-call build has zero.
The gate verifies byte-identical browser modules, shader and shared font
between the measured builds.

| Wasm | SHA-256 |
|---|---|
| Parent | `8129e46bc25530b95220d98074920a839756ec5d16de118eee715f7dc8733461` |
| Candidate | `ed945ec89edaa982605a4f07cd41e098f9988008a539c2b8027c95906984eab0` |
| Import-free candidate | `47edb6cd5f9ba89a1d5f72368680ed5e1db96adf2cc2b4e3a71e36df1aee2c10` |

No new native qualification, dynamic system font rebinding, cache
capacity stress, software or physical device timing gate was run.
