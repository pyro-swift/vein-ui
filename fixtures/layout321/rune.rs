use rune_layout::prelude::*;

fn node(st: &mut LayoutStore, key: u32, style: LayoutStyle, kids: &[SlotId]) -> SlotId {
    let mark = st.begin_children();
    for &k in kids {
        st.push_child(k);
    }
    st.sync_node(key as u64 + 1, key, style, None, false, mark, key == 0)
        .0
}

fn main() {
    for case in ["wrap", "padded", "flex", "tracks", "auto", "nowrap"] {
        let mut st = LayoutStore::new();
        for (step, width) in [331.75, 332., 332.25, 331.75].into_iter().enumerate() {
            st.begin_commit();
            let flex = case == "flex";
            let mut kids = vec![];
            for i in 0..if flex { 2 } else { 4 } {
                let mut s = LayoutStyle::rune_base(FlexDirection::Row);
                s.set_size(Size::new(
                    length(if flex { 164. } else { 80. }),
                    length(20.),
                ));
                s.set_min_width(length(80.));
                s.set_flex_grow(if flex { 1. } else { 0. });
                s.set_flex_shrink(if flex { 1. } else { 0. });
                kids.push(node(&mut st, i + 3, s, &[]));
            }
            let mut s = LayoutStyle::rune_base(FlexDirection::Row);
            s.set_width(percent(1.));
            s.set_flex_shrink(0.);
            s.set_gap(4., 4.);
            if case == "padded" {
                s.set_pad_left(7.);
                s.set_pad_right(11.);
            }
            match case {
                "tracks" => s.set_grid_columns(&[(80., 0.); 3]),
                "auto" => s.set_auto_fill_columns(80.),
                "wrap" | "padded" => s.set_flex_wrap(FlexWrap::Wrap),
                _ => (),
            }
            let row = node(&mut st, 2, s, &kids);
            let mut wrapper = LayoutStyle::rune_base(FlexDirection::Column);
            wrapper.set_width(length(if case == "padded" { width + 18. } else { width }));
            let panel = node(&mut st, 1, wrapper, &[row]);
            let mut outer = LayoutStyle::rune_base(FlexDirection::Column);
            outer.set_width(length(800.));
            let root = node(&mut st, 0, outer, &[panel]);
            st.finish_flatten();
            st.compute_layout(root, Size::MAX_CONTENT, |inp, _, style| {
                rune_layout::compute_leaf_layout(inp, style, |_, _| Size::ZERO)
            });
            let boxes: Vec<_> = std::iter::once(row)
                .chain(kids)
                .map(|id| {
                    let b = st.box_layout(id);
                    [b.x, b.y, b.w, b.h]
                })
                .collect();
            println!("[{case:?},{step},{boxes:?}]");
        }
    }
}
