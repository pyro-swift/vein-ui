"""Select typed declarations in a disposable copy of the frozen witness."""
from pathlib import Path
import sys


def replace_exact(text, old, new):
    if text.count(old) != 1:
        raise ValueError(f"Unrecognised frozen fixture declaration: {old}")
    return text.replace(old, new)


root = Path(sys.argv[1])
model = root / "model.blood"
text = model.read_text()
for key in (1, 2):
    text = replace_exact(
        text,
        f'    v.describe(if s.active=={key}u32 {{ui.EXPANDED}} else {{0u8}},"")',
        f'    declare_trigger(mut v,s.active=={key}u32,panel({key}u32))',
    )
text = replace_exact(text, "    v.end(move base)", '''    v.button_box("malformed","Invalid popup",.Fixed(112.0),.Fixed(32.0),control,.Keep)
    declare_malformed(mut v,unrelated())
    v.end(move base)''')
if (root / "view.blood").is_file():
    # Additional unsupported-shape witness: one real autocomplete editor, no
    # ordinary direct child proxy. This is separate from the three qualified modes.
    text = replace_exact(text, "enum Msg { OpenA, OpenB, Replace, Close, Panel, Keep }",
        "enum Msg { OpenA, OpenB, Replace, Close, Panel, Keep, Edit(str) }")
    text = replace_exact(text, "face:u8=ui.FACE_MEDIUM }",
        'face:u8=ui.FACE_MEDIUM, draft:str="", variant:u32=0u32 }')
    text = replace_exact(text, "    declare_trigger(mut v,s.active==1u32,panel(1u32))",
        """    if s.mode==3u32 && s.variant==1u32 {
            v.describe_composite(ui.CompositeSem{role:.SelectOnlyComboBox,expanded:s.active==1u32,controls:panel(1u32)})
        } else if s.mode==3u32 && s.variant==2u32 {v.describe(ui.EXPANDED,"")}
        else {declare_trigger(mut v,s.active==1u32,panel(1u32))}""")
    text = replace_exact(text, '        v.describe_dialog()\n        v.describe_label(if s.active==1u32 {"Adjust settings"} else {"Review settings"})',
        '''        if s.mode==3u32 && s.variant==1u32 {
            v.describe_composite(ui.CompositeSem{role:.ListBox})
            v.describe_label("Choices")
        } else {
            v.describe_dialog()
            v.describe_label(if s.active==1u32 {"Adjust settings"} else {"Review settings"})
        }''')
    text = replace_exact(text, '        v.button_box("close",if s.panel_hits>0u32 {"Done after panel"} else {"Done"},.Fixed(120.0),.Fixed(32.0),control,.Close)\n        v.button_box("replace","Replace",.Fixed(120.0),.Fixed(32.0),control,.Replace)',
        '''        if s.mode==3u32 && s.variant==1u32 {
            v.button_box("option","One",.Fixed(120.0),.Fixed(32.0),control,.Close)
            v.describe_composite(ui.CompositeSem{role:.Option})
        } else if s.mode==3u32 {
                v.field("entry","Suggestions",s.draft,ui.FieldSpec{h:.Fixed(32.0)}){move t=>.Edit(move t)}
                v.describe_composite(ui.CompositeSem{role:.TextEntry,list_autocomplete:true})
            } else {
                v.button_box("close",if s.panel_hits>0u32 {"Done after panel"} else {"Done"},.Fixed(120.0),.Fixed(32.0),control,.Close)
                v.button_box("replace","Replace",.Fixed(120.0),.Fixed(32.0),control,.Replace)
            }''')
    text = replace_exact(text, ".OpenA=>{s.active=1u32;c.focus(close(1u32))}",
        """.OpenA=>{
                if s.mode==3u32 && s.active==1u32 {s.active=0u32;c.focus(anchor_a())}
                else {s.active=1u32;c.focus(if s.mode==3u32 {panel(1u32).child("entry")} else {close(1u32)})}
            }""")
    text = replace_exact(text, ".OpenB=>{s.active=2u32;c.focus(close(2u32))}",
        """.OpenB=>{
                if s.mode==3u32 && s.active==2u32 {s.active=0u32;c.focus(anchor_b())}
                else {s.active=2u32;c.focus(if s.mode==3u32 {panel(2u32).child("entry")} else {close(2u32)})}
            }""")
    text = replace_exact(text, ".Keep=>()",
        """.Keep=>{if s.mode==3u32 {
                if s.variant==0u32 && s.active==0u32 {s.variant=1u32;s.active=1u32;c.focus(anchor_a())}
                else if s.variant==1u32 {s.variant=2u32;s.active=0u32;c.focus(anchor_a())}
                else if s.variant==2u32 {s.variant=0u32;c.focus(anchor_a())}
            }}
            .Edit(value)=>{s.draft=move value}""")
model.write_text(text)

view = root / "view.blood"
if view.is_file():
    view.write_text(replace_exact(view.read_text(), "if (value&15u32)>2u32 || value>18u32", "if (value&15u32)>3u32 || value>19u32"))

native = root / "native_tests.blood"
if native.is_file():
    text = replace_exact(native.read_text(), """    // Existing plain description marks have no typed popup relationship.
    assert n.composite.is_none()""", """    if typed_popup() && id!=unrelated() {
        let .Some(c)=n.composite else {assert false;return}
        assert c.role is .DialogTrigger && c.expanded==expanded
        assert c.controls==(if !expanded {ui.Id.none()} else if id==anchor_a() {panel(1u32)} else {panel(2u32)})
    } else {assert n.composite.is_none()}
    let invalid=ui.key("root").child("base").child("malformed")
    if scene.a11y.node(invalid) is .Some(bad) {
        assert bad.composite.is_none() && (bad.flags&ui.EXPANDED)==0u8
    }""")
    # The selected native profile does not include the separate modal-scope
    # authority. Do not weaken the historical full native modal gate.
    if "--nonmodal" in sys.argv[2:]:
        text = replace_exact(
            text, "for mode in 0u32..3u32 {",
            "for mode in 0u32..3u32 {\n        if mode==1u32 {continue}",
        )
    native.write_text(text)
