use rune::{AppSpec, Cx, El, TextEdit, Tx, col, text, text_input, tok::TextStyle};

unsafe extern "C" {
    fn step323() -> u64;
    fn mark323(kind: u64) -> u64;
}

struct State {
    draft: TextEdit,
    actions: [usize; 3],
    edits: usize,
    replaced: usize,
    change: u64,
    tick: usize,
    restore: bool,
}

fn button(i: usize) -> El {
    let label = ["First", "Second", "Replacement"][i];
    text(label)
        .key(["a", "b", "c"][i])
        .role("button")
        .label(label)
        .focusable(true)
        .hit()
        .size(240., 40.)
        .on_focus_change_any(move |on, _| {
            if on {
                unsafe {
                    mark323(102 + i as u64);
                }
            }
        })
        .on_press(move |s: &mut State| {
            s.actions[i] += 1;
            unsafe {
                mark323(50);
            }
        })
}

fn view(s: &State, _: &mut Cx<State>) -> El {
    let mut root = col().w_full().h_full();

    let replaced = s.change == 2;
    root = root.child(
        text_input(&s.draft, TextStyle::new(16., 400.))
            .single_line()
            .key("draft")
            .label("Draft")
            .size(240., 40.)
            .on_edit(|s: &mut State| &mut s.draft)
            .on_focus_change_any(|on, _| {
                if on {
                    unsafe {
                        mark323(101);
                    }
                }
            })
            .on_input_change(move |s: &mut State, _| {
                s.edits += 1;
                s.replaced += replaced as usize;
                unsafe {
                    mark323(50);
                }
            }),
    );
    if s.change == 1 {
        root = root.child(button(1))
    }
    root = root.child(button(if s.change == 3 { 2 } else { 0 }));
    if s.change != 1 {
        root = root.child(button(1))
    }
    root.child(text(&format!("Refresh {}", s.tick)))
}

fn poll(s: &mut State, clock: f64, tx: &mut Tx) -> bool {
    tx.wake_at(clock + 0.01);
    if s.restore {
        tx.focus("draft", true);
        s.restore = false;
        return true;
    }
    let n = unsafe { step323() };
    match n {
        1 => tx.focus("draft", true),
        2 => tx.focus("a", true),
        10..=14 => {
            s.tick += 1;
            s.change = n - 10;
            if n == 12 {
                s.draft = TextEdit::new(s.draft.text.clone());
            }
            if n == 14 {
                tx.focus("a", true);
                s.restore = true;
            }
        }
        20 => s.tick += 1,
        30 => {
            let [a, b, c] = s.actions;
            eprintln!(
                "RESULT {a} {b} {c} {} {} [{}]",
                s.edits, s.replaced, s.draft.text
            );
            std::process::exit(0)
        }
        _ => return false,
    }
    unsafe {
        mark323(n);
    }
    true
}
fn main() {
    let mut spec = AppSpec::new(
        "Input323",
        (400., 280.),
        || State {
            draft: TextEdit::new(""),
            actions: [0; 3],
            edits: 0,
            replaced: 0,
            change: 0,
            tick: 0,
            restore: false,
        },
        view,
    );
    spec.poll = Some(poll);
    rune::run(spec);
}
