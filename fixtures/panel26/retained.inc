namespace vein_anchor_projection_test
fn confirm_typed(mut t: vein_ui_engine.Tree, fence: u64) {
    let .Some(stamp) = t.prepared_stamp() else { assert false; return }
    let receipt = ui.authority.Submission { stamp, device_gen: 1, fence }
    assert t.submit_present(receipt) && t.confirm_present(receipt, .Displayed)
}

priv fn mixed_panel(visible: bool, width: f32, anchor: bool) -> Vec<vein_ui_engine.Node> {
    let roots: Vec<vein_ui_engine.Node> = []
    if anchor { roots.push(vein_ui_engine.Node { key: "base", kind: .Column, children: [
        vein_ui_engine.Node { key: "trigger", kind: .Button { label: "Open", action: 1u64 }, layout: ui.Box.fixed(60.0, 20.0) }
    ] }) }
    if visible {
        roots.push(vein_ui_engine.Node { key: "panel", kind: .Portal { spec: vein_ui_engine.OverlaySpec {
            anchor: vein_ui_engine.node_id("base", "trigger"), margin: 0.0, offset_main: 0.0,
            modal: true, dismiss_action: 3u64
        } }, layout: ui.Box { w: .Fixed(width), h: .Hug }, children: [
            vein_ui_engine.Node { key: "text", kind: .Text { label: "A narrow panel with several words and more text.\n中文换行测试 👋👋" }, layout: ui.Box { w: .Fill, h: .Hug } },
            vein_ui_engine.Node { key: "done", kind: .Button { label: "Done", action: 2u64 }, layout: ui.Box { w: .Fill, h: .Fixed(24.0) } }
        ] })
    }
    roots
}

test "retained portal sizes mixed text and restores focus after confirmed dismissal" {
    let t = vein_ui_engine.Tree.open(64, 400.0, 600.0)
    defer vein_ui_engine.Tree.close(move t)
    let shell = ui.FakeShell {}
    let trigger = vein_ui_engine.node_id("base", "trigger")
    let panel = vein_ui_engine.overlay_id("panel")
    let done = panel.child("done")
    t.commit_nodes(0, mixed_panel(false, 120.0, true), mut shell, ui.OutlineText {})?
    confirm_typed(mut t, 1)
    t.input(.Focus { id: trigger })
    assert t.focused() == trigger
    t.commit_nodes(1, mixed_panel(true, 120.0, true), mut shell, ui.OutlineText {})?
    assert t.control(done) is .None
    confirm_typed(mut t, 2)
    let .Some(p) = t.rect_of(panel) else { assert false; return }
    let .Some(d) = t.rect_of(done) else { assert false; return }
    assert p.w == 120.0
    assert p.y == 20.0
    assert p.h == 104.0
    assert d.y == p.y + 80.0
    let .Some(parent) = t.displayed_semantic_parent(panel) else { assert false; return }
    assert parent != trigger && parent != ui.Id.none()
    assert t.control(trigger) is .None
    assert t.displayed_semantic_parent(done) == .Some(panel)
    assert t.label(done) == "Done, button"
    t.input(.Down { x: d.x + 10.0, y: d.y + 12.0 })
    t.input(.Up { x: d.x + 10.0, y: d.y + 12.0 })
    assert t.take_action() == .Some(2u64)
    assert t.take_action() is .None
    t.input(.Focus { id: done })
    assert t.focused() == done
    t.input(.Key { key: .Escape })
    assert t.take_action() == .Some(3u64)
    t.commit_nodes(2, mixed_panel(false, 120.0, true), mut shell, ui.OutlineText {})?
    confirm_typed(mut t, 3)
    assert t.focused() == trigger
    assert t.control(done) is .None
}

test "retained resize and outside dismissal use confirmed scopes" {
    for remove in [false, true] {
        let t = vein_ui_engine.Tree.open(64, 400.0, 600.0)
        defer vein_ui_engine.Tree.close(move t)
        let sh = ui.FakeShell {}
        let trigger = vein_ui_engine.node_id("base", "trigger")
        let panel = vein_ui_engine.overlay_id("panel")
        let done = panel.child("done")
        t.commit_nodes(0, mixed_panel(false, 240.0, true), mut sh, ui.OutlineText {})?
        confirm_typed(mut t, 1)
        t.input(.Focus { id: trigger })
        let rev = 1u64
        let wide = 0.0f32
        for width in [240.0f32, 120.0, 240.0] {
            t.commit_nodes(rev, mixed_panel(true, width, true), mut sh, ui.OutlineText {})?
            rev += 1u64
            confirm_typed(mut t, rev)
            let .Some(p) = t.rect_of(panel) else { assert false; return }
            let .Some(d) = t.rect_of(done) else { assert false; return }
            assert p.w == width && p.h == d.y - p.y + d.h
            if rev == 2u64 { wide = p.h } else if rev == 3u64 { assert p.h > wide } else { assert p.h == wide }
            assert t.displayed_semantic_parent(done) == .Some(panel)
            t.input(.Down { x: d.x + 10.0, y: d.y + 12.0 })
            t.input(.Up { x: d.x + 10.0, y: d.y + 12.0 })
            assert t.take_action() == .Some(2u64)
            assert t.take_action() is .None
        }
        t.input(.Focus { id: done })
        let .Some(old) = t.control(done) else { assert false; return }
        if !remove {
            t.input(.Down { x: 390.0, y: 590.0 })
            t.input(.Up { x: 390.0, y: 590.0 })
            assert t.take_action() == .Some(3u64)
            assert t.take_action() is .None
        }
        t.commit_nodes(rev, mixed_panel(remove, 240.0, !remove), mut sh, ui.OutlineText {})?
        confirm_typed(mut t, rev + 1u64)
        assert t.control(done) is .None
        t.dispatch(old)
        assert t.take_action() is .None
        if remove { assert t.focused() != trigger && t.focused() != done } else { assert t.focused() == trigger }
    }
}
