namespace ui.autofit_witness

priv fn auto_fit_intrinsic_witness(_state:u64,mut v:ui.View<u64>) {
    let window=v.open_col("window",ui.Box.fill())
    let panel=v.open_col("panel",ui.Box{w:.Fixed(374.0),h:.Hug})
    let grid=v.open_planned_grid("grid",ui.Box{w:.Fill,h:.Hug,gap:4.0},4u64)
    v.spacer("a",.Fixed(100.0),.Fixed(30.0))
    v.spacer("b",.Fixed(80.0),.Fixed(30.0))
    v.spacer("c",.Fixed(92.0),.Fixed(30.0))
    v.spacer("d",.Fixed(86.0),.Fixed(30.0))
    v.end(move grid)
    assert v.grid_plan(ui.GridPlan{columns:[ui.GridColumn{min:86.0,fraction:1.0}],max_fit:.Some(4u64)})
    v.end(move panel);v.end(move window)
}

test "auto fit intrinsic contributions may exceed an assigned parent" {
    let scene=ui.Scene.open<u64>(32u64,800.0,240.0)
    defer scene.close();scene.prefer(.Instant)
    let shell=ui.FakeShell{}
    let _=scene.step_with(0u64,mut shell,ui.OutlineText{},auto_fit_intrinsic_witness)
    let group=ui.key("window").child("panel").child("grid")
    let .Some(g)=scene.rect_of(group) else {assert false;return}
    let .Some(a)=scene.rect_of(group.child("a")) else {assert false;return}
    let .Some(d)=scene.rect_of(group.child("d")) else {assert false;return}
    let _=dbg("AUTO_FIT group=${g.w} first=${a.x},${a.w} fourth=${d.x},${d.w} group_right=${g.right()} last_right=${d.right()}")
    assert g.w==374.0 && a.y==d.y
    // This demonstrates the existing policy, not a normative defect.
    // A contained auto-fit policy would keep the last child in g, wrapping
    // before placement if these non-shrinkable contents cannot fit in four tracks.
    assert d.right()==g.right()+2.0
}
