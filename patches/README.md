# Blood compatibility patches

Follow [ADR-0006](../docs/adr/0006-prefer-upstream-releases.md). Daily work, CI and releases use Stable Blood 0.0.26 for the portable engine and each qualified native pin. [Blood v0.0.30](../evidence/blood30/README.md) is Candidate only.

Run `scripts/check-blood30-stock.sh "$pin"` for the isolated Candidate layout check.
The [frozen dev experiment](../evidence/blood-head/pin.txt) used commit 2843736. Its version string does not identify the official release.

The engine consumes Blood's UI package rather than copying it into the repository. These patch files and their SHA-256 manifests are applied to a disposable source archive, never an installed toolchain. Keep patch preimages, postimages and version identifiers together.

[Blood 0.0.27 profiles](blood-v0.0.27-profiles.json) use checked 0.0.26 patch inputs with version-specific context changes and four [opt-in Mac field layers](../docs/mac-field-route27.md#opt-in-field-profiles) for 0.0.27. Use the [0.0.27 staging guide](../docs/blood27.md) and a fresh archive.

| Profile | Entry point |
|---|---|
| Blood 0.0.26 portable | [stage-blood26-portable.sh](../scripts/stage-blood26-portable.sh) |
| Blood 0.0.26 optional Mac Metal | [stage-blood26-mac-host.sh](../scripts/stage-blood26-mac-host.sh), optional accepted-frame trace |
| Blood 0.0.26 Mac coverage experiment | [Fixture only](../scripts/mac-cover26.sh) after receipts, [scope and rollback](../docs/mac-cover26.md) |
| Blood 0.0.26 experimental immutable line | [Isolated stage](../scripts/stage-blood26-line-route.sh) for [headless proof and rollback](../docs/line-route26.md) only |
| Blood 0.0.26 optional Mac hierarchy | [stage-blood26-mac-hierarchy.sh](../scripts/stage-blood26-mac-hierarchy.sh) after receipts, [scope and removal](../docs/mac-hierarchy26.md) |
| Blood 0.0.26 optional Mac active descendant | [stage-blood26-mac-active.sh](../scripts/stage-blood26-mac-active.sh) after hierarchy, [scope and removal](../docs/mac-active26.md) |
| Blood 0.0.26 optional Mac outline notifications | [stage-blood26-mac-outline-posts.sh](../scripts/stage-blood26-mac-outline-posts.sh) after active, [scope and removal](../docs/mac-outline-posts26.md) |
| Blood 0.0.26 optional Windows UIA provider guard | [native red/green gate](../scripts/win-uia-incarnation.ps1) |
| Blood 0.0.26 optional Windows D3D11 | [source lock](blood-v0.0.26-win-d3d11.lock.json), [stage-win-d3d11.py](../scripts/stage-win-d3d11.py) |
| Blood 0.0.26 optional Web triangles | [stage-blood26-web-triangles.sh](../scripts/stage-blood26-web-triangles.sh), [scope and evidence](../docs/web-triangles26.md) |
| Blood 0.0.26 optional Web measured text | [stage-blood26-web-measured-text.sh](../scripts/stage-blood26-web-measured-text.sh), [scope and evidence](../docs/web-measured-text26.md) |
| Blood 0.0.26 optional Web triangle edge coverage (after measured text) | [stage-blood26-web-triangle-aa.sh](../scripts/stage-blood26-web-triangle-aa.sh), [scope and evidence](../docs/web-triangles26.md) |
| Blood 0.0.26 optional macOS variable file weight | [stage](../scripts/stage-blood26-mac-variable-font.sh), [font witness](../docs/font-roles26.md) |
| Blood 0.0.26 optional Web registered font set | [stage](../scripts/stage-blood26-web-font-set.sh), [font witness](../docs/font-roles26.md) |
| Blood 0.0.26 optional Web backing scale (after triangle AA or optional font set) | [stage](../scripts/stage-blood26-web-backing-scale.sh), [scale witness](../docs/web-backing-scale26.md) |

Other patch sets are tied to the historical Blood 0.0.22 and 0.0.25 qualification lanes. Keep them reproducible; do not apply them to a current source archive. Track migration and retirement in [#201](https://github.com/pyro-swift/vein-ui/issues/201) and [#204](https://github.com/pyro-swift/vein-ui/issues/204).
