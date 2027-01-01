# Editable declaration on native profiles

The optional common input declaration patch from the editable list proof
is host-independent. A consumer can use the same `CompositeSem` literal
with `list_autocomplete:true` across the opted-in native and Web source
profiles.

The native profiles add one successor for each currently supported common
role path, rather than changing existing profile identities:

- `portable-focus-roles-input`
- `mac-focus-roles-input`
- `mac-outline-focus-roles-input`
- `mac-outline-field-focus-roles-input`
- `mac-image-focus-roles-input`
- `mac-font-focus-roles-input`
- `win-d3d11-focus-roles-input`
- `mac-trace-focus-roles-input`
- `mac-active-trace-focus-roles-input`
- `mac-outline-trace-focus-roles-input`
- `mac-field-focus-roles-input`

The last profile extends the final full-field-reveal profile rather than
introducing another intermediate field variant. Trace descendants retain
their exact standard-role parent path. In particular, the ordinary Mac
profile can incrementally stage to the trace profile and the trace profile
to the active trace profile; the outline profile similarly supports the
outline trace upgrade. A new native profile contains only the existing
declaration patch and the legacy host profile's patches. No native ABI,
renderer or host accessibility mapping changes.

```sh
scripts/common-roles27.sh "$pin" --input
scripts/common-roles27.sh "$pin" --input "$win_d3d11_workspace"
```

The second command additionally checks Windows D3D11 source from its
separately verified workspace. This is not a Windows runtime test.

The declaration test uses the new typed capability, the old field literal
and its exact unchanged default signature. The native-compiled direct
Scene fixture checks the original accepted logical field through
closed/open/closed, with focus and the ordinary text field unaffected.
The runner uses its existing private scratch lifecycle, and prints its
receipts before cleanup.

This qualifies source compatibility and the representative logical Scene
only, not native AX, UIA, AT-SPI, physical keyboards or screen-reader use.

Observed on Mac arm64 with Blood 0.0.27: all eleven opt-in native package
postimages matched independent host-first application of the declaration
patch. The VM declaration tests passed on all eleven, including the
Windows source lane evaluated by the Mac VM. The two direct native-compiled
Scene tests passed on the portable and final Mac field-reveal profiles.
