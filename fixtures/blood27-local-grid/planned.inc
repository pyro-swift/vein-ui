namespace local_grid

fn cells(mut v: ui.View<u64>) {
    let grid = v.open_planned_grid("grid", ui.Box { w: .Fill, h: .Hug, gap: 4.0 }, 4u64)
    items(mut v)
    v.end(move grid)
    assert v.grid_plan(ui.GridPlan { columns: [ui.GridColumn { min: 80.0, fraction: 1.0 }], max_fit: .Some(4u64) })
}

fn offset(width: f32) -> f32 {
    if width < 332.0 { return 34.0 }
    0.0
}
