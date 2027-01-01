namespace local_grid

fn cells(mut v: ui.View<u64>) {
    let grid = v.open_grid("grid", ui.Box { w: .Fill, h: .Hug, gap: 4.0 },
        [ui.GridTrack.fr(1.0), ui.GridTrack.fr(1.0), ui.GridTrack.fr(1.0), ui.GridTrack.fr(1.0)])
    items(mut v)
    v.end(move grid)
}

fn offset(_width: f32) -> f32 { 0.0 }
