# Verification evidence

Evidence records are immutable snapshots, not generated source or current status claims. A result belongs to its exact source, toolchain, backend and test scope. Read the record before using a number in a release claim.

## Opt-in Blood 0.0.27

- [Qualification and exact Engine handoff](blood27/README.md)
- [E01 Tab, Shift-Tab and field Space during refresh](blood27-mac-navigation/README.md)
- [Mac text delivery and E01 redraw failures](blood27-mac-field-route/README.md)

## Current Blood 0.0.26 reference points

- [Portable verification](blood26-portable/)
- [Optional Mac accepted-frame tracer](blood26-mac-accepted-frame/)
- [Optional Windows D3D11 comparator](win-d3d11-blood26/summary.md)

## Historical qualification

The [compatibility matrix](../docs/compatibility-matrix.md), [desktop readiness](../docs/desktop-release-readiness.md) and [pin and rollback guide](../docs/release-pin-rollback.md) index the older records. Preserve existing paths, hashes and issue references. The repository retains checked-in logs, screenshots, manifests and fixture inputs as evidence. Temporary build outputs and caches belong under the ignored build directory or a temporary workspace. New experiments should record the actual commands, pin, backend, test scope and failures instead of replacing historical results.
