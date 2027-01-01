# Editable list capability

A TextEntry can offer list suggestions independently of whether any options
are currently rendered. Opt in using `list_autocomplete:true` on the same
composite description that holds the transient list relationship:

```blood
v.field("query","Department",s.query,ui.FieldSpec{}){move t=>.Query(move t)}
v.describe_composite(ui.CompositeSem{
    role:.TextEntry,list_autocomplete:true,expanded:s.open,controls:s.list
})
```

The existing control record uses previously unused reserved bit 15 for the
explicit capability. The field's accepted list and active option are still
resolved from the current frame, never a prior list. If no visible options
witness the list, the real input remains a combobox with
`aria-autocomplete="list"`, `aria-expanded="false"` and no list or active
descendant ID. It retains the field description, required/invalid state
and native browser editor. The capability does not create controls or
capture any additional keys. Default false preserves existing TextEntry
declarations and signatures. A legacy reader ignores bit 15.

The independent fixture covers keyboard dismissal, empty results, acceptance,
selection and replacement of the editor. Notes remains a plain textbox; a
closed select-only choice remains a noneditable combobox without autocomplete.

The parent on Blood 0.0.27 and Chrome 159.0.8154.113 reproduced the missing
role, expanded state and autocomplete on both Canvas 2D and WebGPU at 358 CSS
pixels. Existing hint, validation and input identity stayed intact.

The candidate passed 4/4 replays on both backends at 358/700 CSS pixels,
checking actual DOM and Chromium accessibility-tree roles, expanded and
autocomplete properties, current list and active descendant references,
selection, validation descriptions and existing input identity. Dismiss,
empty result and acceptance all preserve the collapsed editable combobox.
The replacement editor receives the capability without inheriting a stale
popup. Browser composition via CDP preedit and commit also preserves the
input and text; this is not physical IME qualification.

Parent and both mixed readers (old host/new Wasm and new host/old Wasm)
passed 6/6 at 358 CSS pixels, retaining legacy semantics. Both modules were
import-free. Native-compiled Web Surface tests passed 28/28, including
unchanged legacy semantic signatures. The pristine gate passed 49/49.

Native platform accessibility mapping and physical screen-reader input
remain outside this Web proof.

The [combined editable Web profiles](../editable-key27/README.md) carry
this capability together with the explicit empty-editor key route and
composition event handling. Replay both profiles with
`scripts/web-common-roles27.sh --editable "$pin"`.
