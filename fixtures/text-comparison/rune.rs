use rune_core::tok::TextStyle;
use rune_text::{Affinity, layout, with_fonts};

fn main() {
    let bytes: &'static [u8] = std::fs::read(std::env::args().nth(1).unwrap())
        .unwrap()
        .leak();
    let _scope = with_fonts(&[bytes], ("Inter", "Inter"));
    for pt in [16., 20.] {
        for text in ["Wide mill", "110088", "e\u{301}x", "A漢"] {
            let mut style = TextStyle::new(pt, 100.);
            if text == "110088" {
                style.features = "'tnum' 1";
            }
            let full = layout(text, &[], style, None);
            let advance: f32 = full.glyph_runs().map(|run| run.advance()).sum();
            for width in [64., 64.56793, 65., 256.] {
                let row = layout(text, &[], style, Some(width));
                let lines = row.lines();
                let matched = row.glyph_runs().all(|r| {
                    r.font_data() == bytes && r.font_index() == 0 && r.glyphs().all(|g| g.id != 0)
                });
                let face = if matched {
                    "matched"
                } else {
                    "fallback-or-missing"
                };
                println!(
                    "layout\t{text}\t{pt}\t{width}\t{advance}\t{}\t{}\t{face}",
                    lines.len(),
                    lines[0].baseline
                );
            }
            if text == "e\u{301}x" {
                for i in [0, 3, 4] {
                    let [x, y, _, h] = full.caret(i, Affinity::Downstream, 1.);
                    println!("caret\t{pt}\t{i}\t{}\t{x}", full.hit(x, y + h / 2.).0);
                }
            }
        }
    }
}
