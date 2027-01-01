"""Add the independent key and font scene to the existing editable choice fixture."""
from pathlib import Path
import sys

view = Path(sys.argv[1]).read_text()
for before, after in [
    ("enum Msg { Query(str), Plain(str), Dismiss, Pick, Replace, Toggle }",
     "enum Msg { Query(str), Plain(str), Dismiss, Pick, Replace, Toggle, Change(str), EmptyKey, KeyReplace, Keep }"),
    ("select:bool=false }", '''select:bool=false
    key_probe:bool=false, key_owned:bool=false, key_swapped:bool=false
    key_value:str="", keys:u32=0u32, edits:u32=0u32, key_face:u8=ui.FACE_MEDIUM
}'''),
    ("pub fn draw(s:Model,mut v:ui.View<Msg>) {",
     "pub fn draw(s:Model,mut v:ui.View<Msg>) {\n    if s.key_probe {draw_key(s,mut v);return}"),
    ("        .Toggle=>s.select=!s.select", '''        .Toggle=>s.select=!s.select
        .Change(t)=>{s.key_value=move t;s.edits+=1u32}
        .EmptyKey=>s.keys+=1u32
        .KeyReplace=>{s.key_swapped=!s.key_swapped;c.focus(ui.key("root").child(if s.key_swapped {"replacement"}else{"entry"}))}
        .Keep=>()'''),
]:
    if view.count(before) != 1:
        raise SystemExit("editable choice fixture changed")
    view = view.replace(before, after)
Path(sys.argv[2]).write_text(view)
