use rune::{AppSpec, Cx, El, tok::{Family, TextStyle}, col, text};

fn view(list: &List, _: &mut Cx<List>) -> El {
    let mut root = col().w_full().h_full().px(96.0).fill(rune_core::color::hex("#ffffff").unwrap());
    for (key, label) in list.rows() {
        root = root.child(
            text(&label)
                .key(&key.to_string())
                .size(200.0, 24.0)
                .font(TextStyle::new(14.0, 400.0).family(Family::Named("Arial")))
                .color(rune_core::color::hex("#000000").unwrap())
                .on_press(move |state: &mut List| state.press(key)),
        );
    }
    root
}

fn main() {
    rune::run(AppSpec::new("List320", (720.0, 480.0), List::default, view));
}
