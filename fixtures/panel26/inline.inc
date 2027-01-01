namespace panel_probe

@derive(Copy)
priv struct InlineState { short: bool, clipped: bool, open: bool = true, count: u64 = 0u64 }

priv fn inline_draw(a: InlineState, mut v: ui.View<u64>) {
    let root = v.open_stack("root", ui.Box.fill())
    let style = v.style(ui.Style { clip_children: a.clipped })
    let h = if a.short { 20.0f32 } else { 140.0f32 }
    let frame = v.open_stack("frame", ui.Box { w: .Fixed(60.0), h: .Fixed(h), style })
    v.button_box("trigger", "Open", .Fixed(60.0), .Fixed(20.0), ui.StyleId.none(), 1u64)
    if a.open {
        let top = v.style(ui.Style { overlay: true, blocks_input: true, clip_children: true })
        let panel = v.open_col("panel", ui.Box { style: top, w: .Fixed(120.0), h: .Hug })
        v.text_box("text", "A narrow panel with several words and more text.\n中文换行测试 👋👋", .Fill, .Hug, ui.StyleId.none())
        v.button_box("done", "Done", .Fill, .Fixed(24.0), ui.StyleId.none(), 2u64)
        v.end(move panel)
    }
    v.end(move frame)
    v.end(move root)
}

priv fn inline_action(mut a: InlineState, move msg: u64, move cmds: ui.Cmds<u64>) -> ui.Cmds<u64> {
    assert msg == 2u64
    a.count += 1u64
    a.open = false
    cmds.focus(ui.key("root").child("frame").child("trigger"))
    cmds
}

test "inline stack height tracks parent even without ancestor clip" {
    for short in [false, true] {
        for clipped in [false, true] {
            let scene = ui.Scene.open<u64>(64, 400.0, 600.0)
            scene.prefer(.Instant)
            let sh = ui.FakeShell {}
            let a = InlineState { short, clipped }
            let _ = scene.step_with(a, mut sh, ui.OutlineText {}, inline_draw)
            let frame = ui.key("root").child("frame")
            let panel = frame.child("panel")
            let .Some(p) = scene.rect_of(panel) else { assert false; return }
            let .Some(d) = scene.rect_of(panel.child("done")) else { assert false; return }
            assert p.w == 120.0
            if short { assert p.h == 20.0 } else { assert p.h == 104.0 }
            assert p.y == 0.0
            let x = d.x + 10.0
            let y = d.y + 12.0
            scene.input_with(mut a, .Down { x, y }, inline_draw, inline_action)
            scene.input_with(mut a, .Up { x, y }, inline_draw, inline_action)
            let _ = scene.step_with(a, mut sh, ui.OutlineText {}, inline_draw)
            if short { assert a.count == 0u64 } else {
                assert a.count == 1u64
                assert scene.focused() == frame.child("trigger")
            }
        }
    }
}
