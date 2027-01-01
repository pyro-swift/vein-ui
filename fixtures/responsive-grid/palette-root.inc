namespace vein_responsive_grid

test "opaque root reflow preserves selected primary control and nonmodal portal owners" {
    let t = vein_ui_engine.Tree.open(64, 640.0, 240.0)
    defer vein_ui_engine.Tree.close(move t)
    let sh = ui.FakeShell {}
    let main = vein_ui_engine.group_id("main")
    let primary = main.child("choices").child("item")
    let extra = main.child("adaptive")
    let panel = vein_ui_engine.overlay_id("details")
    let inspect = panel.child("inspect")
    assert t.set_environment(vein_ui_engine.Environment { surface_background: .Opaque })
    t.commit_nodes(0, [
        vein_ui_engine.Node {
            key: "main", kind: .Column, layout: ui.Box.fill(), container_name: .Some("body")
            children: [
                vein_ui_engine.Node {
                    key: "choices", kind: .Column, layout: ui.Box.fixed(160.0, 32.0)
                    semantics: .Some(ui.CompositeSem { role: .ListBox, active: primary })
                    children: [vein_ui_engine.Node {
                        key: "item", kind: .Button { label: "Primary", action: 1 }
                        semantics: .Some(ui.CompositeSem { role: .Option, selected: true })
                        layout: ui.Box.fixed(160.0, 32.0)
                    }]
                },
                vein_ui_engine.Node {
                    key: "adaptive", kind: .Responsive { container: "body", min_width: 500.0 }
                    children: [vein_ui_engine.Node { key: "show", kind: .Button { label: "More", action: 2 }, layout: ui.Box.fixed(80.0, 30.0) }]
                    wide_children: [vein_ui_engine.Node { key: "extra", kind: .Button { label: "Secondary", action: 3 }, layout: ui.Box.fixed(180.0, 30.0) }]
                }
            ]
        },
        vein_ui_engine.Node {
            key: "details", kind: .Portal { spec: vein_ui_engine.OverlaySpec { anchor: primary, dismiss_action: 4, placement: .RightStart } }
            layout: ui.Box.fixed(96.0, 32.0)
            children: [vein_ui_engine.Node { key: "inspect", kind: .Button { label: "Inspect", action: 5 }, layout: ui.Box.fill() }]
        }
    ], mut sh, ui.OutlineText {})?
    confirm(mut t, 1)
    let .Some(row) = t.control(primary) else { assert false; return }
    let .Some(tool) = t.control(inspect) else { assert false; return }
    t.input(.Focus { id: primary })
    let previous: Option<ui.authority.Pick> = .None
    let fence = 2u64
    for width in [319.0f32, 500.0, 499.0, 640.0] {
        let compact = width < 500.0
        assert t.set_environment(vein_ui_engine.Environment {
            surface_background: .Opaque
            theme: if compact { .Light } else { .Dark }
            backing_scale: if compact { 1.25 } else { 2.0 }
        })
        t.input(.Resize { width, height: 240.0 })
        let _ = t.step_frame(mut sh, ui.OutlineText {})
        confirm(mut t, fence)
        fence += 1
        let .Some(current) = t.control(primary) else { assert false; return }
        let .Some(popup) = t.control(inspect) else { assert false; return }
        let .Some(option) = t.displayed_composite(primary) else { assert false; return }
        assert current.target.owner == row.target.owner && popup.target.owner == tool.target.owner
        assert t.focused() == primary && option.selected
        assert t.displayed_semantic_parent(inspect) == .Some(panel)
        assert t.control(extra.child("show")).is_some() == compact
        assert t.control(extra.child("extra")).is_some() == !compact
        let .Some(rect) = t.rect_of(main) else { assert false; return }
        assert rect.w == width
        let .Some(button) = t.rect_of(primary) else { assert false; return }
        assert button.w == 160.0 && button.h == 32.0
        assert t.take_action().is_none()
        if previous is .Some(old) {
            t.dispatch(old)
            assert t.take_action().is_none()
        }
        if compact {
            let .Some(show) = t.control(extra.child("show")) else { assert false; return }
            if previous is .Some(old) { assert old.target.owner != show.target.owner }
            t.dispatch(show)
            assert t.take_action() == .Some(2u64) && t.take_action().is_none()
            previous = .Some(show)
        }
        assert t.focused() == primary && t.revision() == 1
    }
}
