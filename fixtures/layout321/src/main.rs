use taffy::prelude::*;

fn main() -> Result<(), taffy::TaffyError> {
    for case in [
        "wrap", "padded", "flex", "tracks", "auto", "nowrap", "stale", "extra",
    ] {
        let mut tree = TaffyTree::<()>::new();
        tree.disable_rounding();
        let flex = case == "flex";
        let pad = case == "padded";
        let mut kids = Vec::new();
        for i in 0..if flex { 2 } else { 4 } {
            kids.push(tree.new_leaf(Style {
                size: Size {
                    width: length(if flex { 164. } else { 80. }),
                    height: length(20.),
                },
                min_size: Size {
                    width: length(80.),
                    height: auto(),
                },
                margin: Rect {
                    right: length(if case == "extra" && i == 3 { 4. } else { 0. }),
                    left: length(0.),
                    top: length(0.),
                    bottom: length(0.),
                },
                flex_grow: if flex { 1. } else { 0. },
                flex_shrink: if flex { 1. } else { 0. },
                ..Default::default()
            })?);
        }
        let mut style = Style {
            gap: Size {
                width: length(4.),
                height: length(4.),
            },
            flex_shrink: 0.,
            ..Default::default()
        };
        if pad {
            style.padding.left = length(7.);
            style.padding.right = length(11.);
        }
        match case {
            "tracks" | "auto" => {
                style.display = Display::Grid;
                style.grid_template_columns = if case == "tracks" {
                    vec![length(80.); 3]
                } else {
                    vec![repeat("auto-fill", vec![minmax(length(80.), fr(1.))])]
                };
            }
            "flex" | "nowrap" => (),
            _ => style.flex_wrap = FlexWrap::Wrap,
        }
        style.size.width = percent(1.);
        let row = tree.new_with_children(style, &kids)?;
        let mut wrapper = Style {
            flex_direction: FlexDirection::Column,
            flex_shrink: 0.,
            ..Default::default()
        };
        let panel = tree.new_with_children(wrapper.clone(), &[row])?;
        let root = tree.new_with_children(
            Style {
                size: Size {
                    width: length(800.),
                    height: auto(),
                },
                ..Default::default()
            },
            &[panel],
        )?;
        for (step, width) in [331.75, 332., 332.25, 331.75].into_iter().enumerate() {
            wrapper.size.width = length(if case == "stale" {
                332.
            } else if pad {
                width + 18.
            } else {
                width
            });
            tree.set_style(panel, wrapper.clone())?;
            tree.compute_layout(root, Size::MAX_CONTENT)?;
            let mut boxes = vec![];
            for id in std::iter::once(&row).chain(&kids) {
                let b = tree.layout(*id)?;
                boxes.push([b.location.x, b.location.y, b.size.width, b.size.height]);
            }
            println!("[{case:?},{step},{boxes:?}]");
        }
    }
    Ok(())
}
