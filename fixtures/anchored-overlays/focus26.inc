
test "portal focus survives reflow but not removal and return of the same anchor" {
    let scene = ui.Scene.open<Msg>(32, 320.0, 200.0)
    let s = State {}
    let shell = ui.FakeShell {}
    scene.prefer(.Instant)
    let act = ui.key("root").child("popup").child("act")
    let _ = scene.step_with(s, mut shell, ui.OutlineText {}, draw)
    scene.input_with(mut s, .Focus { id: act }, draw, on)
    assert scene.focused() == act
    s.right = true
    scene.invalidate()
    let _ = scene.step_with(s, mut shell, ui.OutlineText {}, draw)
    assert scene.focused() == act
    s.visible = false
    scene.invalidate()
    let _ = scene.step_with(s, mut shell, ui.OutlineText {}, draw)
    assert scene.control(act) is .None
    assert scene.focused().is_none()
    s.visible = true
    scene.invalidate()
    let _ = scene.step_with(s, mut shell, ui.OutlineText {}, draw)
    assert scene.control(act) is .Some(_)
    assert scene.focused().is_none()
    scene.input_with(mut s, .Key { key: .Enter }, draw, on)
    assert !s.hit
    scene.input_with(mut s, .Focus { id: act }, draw, on)
    scene.input_with(mut s, .Key { key: .Enter }, draw, on)
    assert s.hit
}

fn sibling_draw(s: State, mut v: ui.View<Msg>) {
    v.stack("root", ui.Box.fill()) { mut v => {
        v.button_box("keep", "Keep", .Fixed(80.0), .Fixed(24.0), ui.StyleId.none(), .Pop)
        if s.visible {
            let ov = v.style(ui.Style { overlay: true })
            v.col("popup", ui.Box { w: .Fixed(80.0), h: .Fixed(50.0), style: ov }) { mut v => {
                v.button_box("act", "Inside", .Fill, .Fixed(24.0), ui.StyleId.none(), .Pop)
            } }
            assert v.place_anchor(ui.key("root").child("missing"), ui.AnchorSpec {
                anchor: ui.PtRect.zero(), offset_main: 0, offset_cross: 0, margin: 0,
                placement: .BottomStart, flip: true, shift: true
            }, false)
        }
    } }
}

test "an orphan portal preserves keyboard focus in a sibling" {
    let scene = ui.Scene.open<Msg>(32, 320.0, 200.0)
    let s = State { visible: false }
    let shell = ui.FakeShell {}
    scene.prefer(.Instant)
    let id = ui.key("root").child("keep")
    let _ = scene.step_with(s, mut shell, ui.OutlineText {}, sibling_draw)
    scene.input_with(mut s, .Focus { id }, sibling_draw, on)
    assert scene.focused() == id
    s.visible = true
    scene.invalidate()
    let _ = scene.step_with(s, mut shell, ui.OutlineText {}, sibling_draw)
    assert scene.focused() == id
    scene.input_with(mut s, .Key { key: .Enter }, sibling_draw, on)
    assert s.hit
}
