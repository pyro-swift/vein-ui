namespace local_grid

@derive(Copy)
priv struct Actions {
    width: f32 = 570.0
    flow: bool
    weighted: bool
    selected: u64 = 0u64
    count: u64 = 0u64
}

priv fn buttons(mut v: ui.View<u64>) {
    v.button_box("a", "Go", .Hug, .Fixed(32.0), ui.StyleId.none(), 1u64)
    v.button_box("b", "Show details", .Hug, .Fixed(32.0), ui.StyleId.none(), 2u64)
    v.button_box("c", "Edit", .Hug, .Fixed(32.0), ui.StyleId.none(), 3u64)
    v.button_box("d", "Save copy", .Hug, .Fixed(32.0), ui.StyleId.none(), 4u64)
}

priv fn actions_draw(a: Actions, mut v: ui.View<u64>) {
    let root = v.open_col("root", ui.Box.fill())
    let split = if a.weighted {
        v.open_row("split", ui.Box { w: .Fixed(a.width) })
    } else {
        v.open_grid("split", ui.Box { w: .Fixed(a.width) }, [ui.GridTrack.fr(2.0), ui.GridTrack.fr(1.0)])
    }
    let pane = v.open_col("pane", ui.Box { pad: ui.Insets.all(10.0) })
    if a.flow {
        let row = v.open_row("items", ui.Box { gap: 4.0 })
        buttons(mut v)
        v.end(move row)
        assert v.flow_options(ui.FlowOptions { bounds: ui.LayoutOptions { wrap: .Wrap }, cross_gap: .Some(4.0) })
    } else {
        let group = v.open_planned_grid("items", ui.Box { gap: 4.0 }, 4u64)
        buttons(mut v)
        v.end(move group)
        assert v.grid_plan(ui.GridPlan { columns: [ui.GridColumn { min: 80.0, fraction: 1.0 }], max_fit: .Some(4u64) })
    }
    v.rect("after", ui.Box.fixed(10.0, 10.0))
    v.end(move pane)
    if a.weighted {
        assert v.flow_options(ui.FlowOptions { basis: .Some(0.0), grow: 2.0 })
        v.rect("other", ui.Box.fixed(0.0, 1.0))
        assert v.flow_options(ui.FlowOptions { basis: .Some(0.0), grow: 1.0 })
    } else { v.rect("other", ui.Box.fill()) }
    v.end(move split)
    v.end(move root)
}

priv fn on_action(mut a: Actions, move msg: u64, move cmds: ui.Cmds<u64>) -> ui.Cmds<u64> {
    a.selected = msg
    a.count += 1u64
    cmds
}

priv fn exercise(flow: bool, weighted: bool) {
    let a = Actions { flow, weighted }
    let scene = ui.Scene.open<u64>(64, 1000.0, 360.0)
    scene.prefer(.Instant)
    let sh = ui.FakeShell {}
    let pane = ui.key("root").child("split").child("pane")
    let group = pane.child("items")
    let target = group.child("d")
    let _ = scene.step_with(a, mut sh, ui.OutlineText {}, actions_draw)
    for i in 0u64..4u64 {
        scene.input_with(mut a, .Key { key: .Tab }, actions_draw, on_action)
        let _ = scene.step_with(a, mut sh, ui.OutlineText {}, actions_draw)
    }
    assert scene.focused() == target
    let .Some(wide) = scene.rect_of(target) else { assert false; return }
    for width in [570.0f32, 300.0, 570.0] {
        a.width = width
        scene.invalidate()
        let _ = scene.step_with(a, mut sh, ui.OutlineText {}, actions_draw)
        let .Some(g) = scene.rect_of(group) else { assert false; return }
        let .Some(d) = scene.rect_of(target) else { assert false; return }
        let .Some(after) = scene.rect_of(pane.child("after")) else { assert false; return }
        assert scene.focused() == target
        let .Some(parent) = scene.rect_of(pane) else { assert false; return }
        let .Some(other) = scene.rect_of(ui.key("root").child("split").child("other")) else { assert false; return }
        assert other.x == parent.x + parent.w
        assert other.w == width / 3.0
        assert g.x == parent.x + 10.0 && g.w == parent.w - 20.0
        assert g.w == width * 2.0 / 3.0 - 20.0
        assert after.y == g.y + g.h
        assert after.y == d.y + d.h
        if width == 570.0 { assert d.y == g.y } else { assert d.y > g.y }
        assert d.x >= g.x && d.x + d.w <= g.x + g.w
        if width == 300.0 {
            assert a.selected == 4u64 && a.count == 1u64
            let old_x = wide.x + wide.w / 2.0
            let old_y = wide.y + wide.h / 2.0
            assert old_x > g.x + g.w
            scene.input_with(mut a, .Down { x: old_x, y: old_y }, actions_draw, on_action)
            scene.input_with(mut a, .Up { x: old_x, y: old_y }, actions_draw, on_action)
            let _ = scene.step_with(a, mut sh, ui.OutlineText {}, actions_draw)
            assert a.count == 1u64
        }
        let before = a.count
        let x = d.x + d.w / 2.0
        let y = d.y + d.h / 2.0
        scene.input_with(mut a, .Down { x, y }, actions_draw, on_action)
        scene.input_with(mut a, .Up { x, y }, actions_draw, on_action)
        let _ = scene.step_with(a, mut sh, ui.OutlineText {}, actions_draw)
        assert a.count == before + 1u64 && a.selected == 4u64
    }
    scene.input_with(mut a, .Key { key: .Enter }, actions_draw, on_action)
    let _ = scene.step_with(a, mut sh, ui.OutlineText {}, actions_draw)
    assert a.count == 4u64 && a.selected == 4u64
}

test "flow under a padded fractional track" { exercise(true, false) }
test "planned grid under a padded fractional track" { exercise(false, false) }
test "flow under a padded weighted row" { exercise(true, true) }
test "planned grid under a padded weighted row" { exercise(false, true) }
