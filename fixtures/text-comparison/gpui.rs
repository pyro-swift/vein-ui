use gpui::{FontFeatures, PlatformTextSystem, TextRun, TextSystem, WindowTextSystem, font, px};
use gpui_platform_apple::AppleTextSystem;
use std::sync::Arc;

// CoreText can return a reconstructed SFNT. Compare the outline, character
// map and variation tables rather than file padding or directory order.
fn table<'a>(data: &'a [u8], tag: &[u8; 4]) -> Option<&'a [u8]> {
    let count = u16::from_be_bytes(data.get(4..6)?.try_into().ok()?);
    let record = data
        .get(12..)?
        .chunks_exact(16)
        .take(count.into())
        .find(|r| &r[..4] == tag)?;
    let offset = u32::from_be_bytes(record[8..12].try_into().ok()?) as usize;
    let len = u32::from_be_bytes(record[12..16].try_into().ok()?) as usize;
    data.get(offset..offset.checked_add(len)?)
}

fn main() {
    let bytes = std::fs::read(std::env::args().nth(1).unwrap()).unwrap();
    let apple = Arc::new(AppleTextSystem::new());
    apple.add_fonts(vec![bytes.clone().into()]).unwrap();
    let system = Arc::new(TextSystem::new(apple.clone()));
    let window = WindowTextSystem::new(system.clone());
    for pt in [16., 20.] {
        for text in ["Wide mill", "110088", "e\u{301}x", "A漢"] {
            let mut font = font("Inter");
            font.weight = gpui::FontWeight::THIN;
            if text == "110088" {
                font.features = FontFeatures::new([("tnum".parse().unwrap(), 1)]);
            }
            let expected = apple.font_id(&font).unwrap();
            let runs = [TextRun {
                len: text.len(),
                font,
                color: Default::default(),
                background_color: None,
                underline: None,
                strikethrough: None,
            }];
            for width in [64., 64.56793, 65., 256.] {
                let rows = window
                    .shape_text(text.into(), px(pt), &runs, Some(px(width)), None)
                    .unwrap();
                assert_eq!(rows.len(), 1);
                let row = &rows[0];
                let full = &row.unwrapped_layout;
                let matched = full.runs.iter().all(|r| {
                    apple.font_data(r.font_id).is_some_and(|d| {
                        r.font_id == expected
                            && d.index == 0
                            && [b"glyf", b"cmap", b"gvar"].iter().all(|tag| {
                                table(&bytes, tag).is_some_and(|reference| {
                                    table(d.data.as_ref().as_ref(), tag) == Some(reference)
                                })
                            })
                    }) && r.glyphs.iter().all(|g| g.id.0 != 0)
                });
                let face = if matched {
                    "matched"
                } else {
                    "fallback-or-missing"
                };
                let baseline = system.baseline_offset(full.runs[0].font_id, px(pt), px(pt * 1.25));
                println!(
                    "layout\t{text}\t{pt}\t{width}\t{}\t{}\t{}\t{face}",
                    f32::from(full.width),
                    row.wrap_boundaries.len() + 1,
                    f32::from(baseline)
                );
                if matched && text == "Wide mill" && width == 256. {
                    let run = &full.runs[0];
                    for scale in [1., 2.] {
                        let params = gpui::RenderGlyphParams {
                            font_id: run.font_id,
                            glyph_id: run.glyphs[0].id,
                            font_size: px(pt),
                            scale_factor: scale,
                            subpixel_variant: Default::default(),
                            is_emoji: false,
                            subpixel_rendering: false,
                            dilation: 0,
                        };
                        let bounds = apple.glyph_raster_bounds(&params).unwrap();
                        let (size, mask) = apple.rasterize_glyph(&params, bounds).unwrap();
                        let (w, h) = (size.width.0, size.height.0);
                        assert_eq!(mask.len(), (w * h) as usize);
                        let ink = mask.iter().filter(|&&a| a != 0).count();
                        println!("mask\tW\t{pt}\t{scale}\t{w}\t{h}\t{ink}");
                    }
                }
                if text == "e\u{301}x" && width == 256. {
                    for i in [0, 3, 4] {
                        let x = full.x_for_index(i);
                        println!(
                            "caret\t{pt}\t{i}\t{}\t{}",
                            full.closest_index_for_x(x),
                            f32::from(x)
                        );
                    }
                }
            }
        }
    }
}
