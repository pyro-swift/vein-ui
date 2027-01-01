// Compare equally sized rows in the same native bitmap. Stay inside the
// controls so a border, fill or unrelated label cannot satisfy the test.
priv fn row_difference(pixels: [u8], width: u64, a: ui.Rect, b: ui.Rect, scale: u64, left: u64, right: u64) -> u64 {
    assert a.w == b.w && a.h == b.h && a.x == b.x && a.y != b.y
    let count = 0u64
    for dy in 5u64*scale..(a.h.to_u64()-5u64)*scale {
        for dx in left*scale..right*scale {
            let x = a.x.to_u64()*scale + dx
            let i = ((a.y.to_u64()*scale + dy)*width+x)*4u64
            let j = ((b.y.to_u64()*scale + dy)*width+x)*4u64
            let v = pixels[i+1u64].to_u64()
            let ref = pixels[j+1u64].to_u64()
            if v > ref+32u64 || ref > v+32u64 { count += 1u64 }
        }
    }
    count
}

priv fn text_panel() -> Vec<vein_ui_engine.Node> {
    [
        vein_ui_engine.Node {
            key: "panel"
            kind: .Column
            layout: ui.Box { w: .Fill, h: .Fill }
            paint: vein_ui_engine.NodePaint { fill_role: .Some(.Background) }
            children: [
                vein_ui_engine.Node { key: "title", kind: .Text { label: "活动 Activity" }, layout: ui.Box.fixed(220.0, 32.0) },
                vein_ui_engine.Node { key: "space", kind: .Text { label: "" }, layout: ui.Box.fixed(220.0, 32.0) },
                vein_ui_engine.Node { key: "search", kind: .Field { label: "", value: "内存 42" }, layout: ui.Box.fixed(220.0, 32.0) },
                vein_ui_engine.Node { key: "ghost", kind: .Field { label: "Filter", value: "" }, layout: ui.Box.fixed(220.0, 32.0) },
                vein_ui_engine.Node { key: "empty", kind: .Field { label: "", value: "" }, layout: ui.Box.fixed(220.0, 32.0) },
            ]
        }
    ]
}

priv fn verify_text_panel(data: [u8], light: bool, scale: u64, title: ui.Rect, space: ui.Rect, field: ui.Rect, ghost: ui.Rect, empty: ui.Rect) {
    let w = 241u64*scale
    let size = w*181u64*scale*4u64
    assert data.len() == size
    if light { assert data[size-3u64] > 200u8 } else { assert data[size-3u64] < 48u8 }
    assert row_difference(data,w,title,space,scale,0u64,24u64) > 8u64
    assert row_difference(data,w,title,space,scale,35u64,110u64) > 8u64
    assert row_difference(data,w,title,space,scale,140u64,210u64) == 0u64
    for row in [field,ghost] {
        assert row_difference(data,w,row,empty,scale,6u64,110u64) > 8u64
        assert row_difference(data,w,row,empty,scale,140u64,210u64) == 0u64
    }
}
