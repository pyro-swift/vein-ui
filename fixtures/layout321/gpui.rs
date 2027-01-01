use gpui::{div, prelude::*, px, size, Point, TestAppContext};
use std::{cell::RefCell, rc::Rc};

#[test]
fn layout321() {
    let mut cx = TestAppContext::single();
    let mut visual = cx.add_empty_window();
    for case in ["wrap", "padded", "flex", "nowrap"] {
        for (step, width) in [331.75, 332., 332.25, 331.75].into_iter().enumerate() {
            let row = Rc::new(RefCell::new(Vec::new()));
            let children = Rc::new(RefCell::new(Vec::new()));
            let outer = row.clone();
            let inner = children.clone();
            let flex = case == "flex";
            visual.draw(Point::default(), size(px(800.), px(100.)), |window, _| {
                assert_eq!(window.scale_factor(), 2.0);
                let mut panel = div().flex().flex_row().gap(px(4.)).w_full().flex_shrink_0();
                if case == "padded" {
                    panel = panel.pl(px(7.)).pr(px(11.));
                }
                if case == "wrap" || case == "padded" {
                    panel = panel.flex_wrap();
                }
                div().flex().flex_col().w(px(800.)).child(
                    div()
                        .flex()
                        .flex_col()
                        .w(px(if case == "padded" { width + 18. } else { width }))
                        .on_children_prepainted(move |v, _, _| *outer.borrow_mut() = v)
                        .child(
                            panel
                                .on_children_prepainted(move |v, _, _| *inner.borrow_mut() = v)
                                .children((0..if flex { 2 } else { 4 }).map(|_| {
                                    let rect = div().min_w(px(80.)).h(px(20.));
                                    if flex {
                                        rect.w(px(164.)).flex_grow_1().flex_shrink_1()
                                    } else {
                                        rect.w(px(80.)).flex_shrink_0()
                                    }
                                })),
                        ),
                )
            });
            assert_eq!(row.borrow().len(), 1);
            assert_eq!(children.borrow().len(), if flex { 2 } else { 4 });
            let boxes: Vec<[f32; 4]> = row
                .borrow()
                .iter()
                .chain(children.borrow().iter())
                .map(|b| {
                    [
                        b.origin.x.into(),
                        b.origin.y.into(),
                        b.size.width.into(),
                        b.size.height.into(),
                    ]
                })
                .collect();
            println!("LAYOUT321 [{case:?},{step},{boxes:?}]");
        }
    }
}
