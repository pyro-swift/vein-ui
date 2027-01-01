// Compiled after the pinned GPUI example's TextInput.
actions!(trial, [Forward, Reverse]);
unsafe extern "C" {
    fn step323() -> u64;
    fn mark323(kind: u64) -> u64;
}

struct Trial {
    field: Entity<TextInput>,
    handles: Vec<FocusHandle>,
    actions: [usize; 3],
    edits: usize,
    replaced: usize,
    change: u64,
    tick: usize,
    last: String,
}

fn field(cx: &mut Context<Trial>, focus: FocusHandle, content: SharedString) -> Entity<TextInput> {
    let len = content.len();
    let field = cx.new(|_| TextInput {
        focus_handle: focus,
        content,
        placeholder: "Draft".into(),
        selected_range: len..len,
        selection_reversed: false,
        marked_range: None,
        last_layout: None,
        last_bounds: None,
        is_selecting: false,
    });
    cx.observe(&field, |s, f, cx| {
        let value = f.read(cx).content.to_string();
        if value != s.last {
            s.edits += 1;
            s.replaced += (s.change == 2 && f == s.field) as usize;
            s.last = value;
            unsafe {
                mark323(50);
            }
        }
    })
    .detach();
    field
}

impl Trial {
    fn poll(&mut self, w: &mut Window, cx: &mut Context<Self>) {
        cx.on_next_frame(w, Self::poll);
        let n = unsafe { step323() };
        match n {
            1 | 2 => w.focus(&self.handles[n as usize - 1], cx),
            10..=14 => {
                self.tick += 1;
                self.change = n - 10;
                if n == 12 {
                    let value = self.field.read(cx).content.clone();
                    self.field = field(cx, self.handles[0].clone(), value);
                }
                if n == 14 {
                    w.focus(&self.handles[1], cx);
                    if self.handles[1].is_focused(w) {
                        unsafe {
                            mark323(102);
                        }
                    }
                    w.focus(&self.handles[0], cx);
                }
            }
            20 => self.tick += 1,
            30 => {
                let [a, b, c] = self.actions;
                eprintln!(
                    "RESULT {a} {b} {c} {} {} [{}]",
                    self.edits,
                    self.replaced,
                    self.field.read(cx).content
                );
                std::process::exit(0)
            }
            _ => return,
        }
        cx.notify();
        unsafe {
            mark323(n);
        }
    }
}

impl Render for Trial {
    fn render(&mut self, _: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        let button = |i: usize| {
            let label = ["First", "Second", "Replacement"][i];
            div()
                .id(label)
                .track_focus(&self.handles[i + 1])
                .h(px(40.))
                .child(label)
                .on_click(cx.listener(move |s, _, _, _| {
                    s.actions[i] += 1;
                    unsafe {
                        mark323(50);
                    }
                }))
        };
        let mut root = div()
            .size_full()
            .flex()
            .flex_col()
            .bg(white())
            .text_color(black())
            .on_action(cx.listener(|_, _: &Forward, w, cx| w.focus_next(cx)))
            .on_action(cx.listener(|_, _: &Reverse, w, cx| w.focus_prev(cx)));

        root = root.child(div().id("draft").child(self.field.clone()));
        if self.change == 1 {
            root = root.child(button(1))
        }
        root = root.child(button(if self.change == 3 { 2 } else { 0 }));
        if self.change != 1 {
            root = root.child(button(1))
        }
        root.child(format!("Refresh {}", self.tick))
    }
}

fn main() {
    application().run(|cx: &mut App| {
        cx.bind_keys([
            KeyBinding::new("tab", Forward, None),
            KeyBinding::new("shift-tab", Reverse, None),
        ]);
        let bounds = Bounds::centered(None, size(px(400.), px(280.)), cx);
        cx.open_window(
            WindowOptions {
                window_bounds: Some(WindowBounds::Windowed(bounds)),
                ..Default::default()
            },
            |w, cx| {
                cx.new(|cx| {
                    let handles: Vec<_> =
                        (0..4).map(|_| cx.focus_handle().tab_stop(true)).collect();
                    for (i, h) in handles.iter().enumerate() {
                        cx.on_focus(h, w, move |_, _, _| unsafe {
                            mark323(101 + i as u64);
                        })
                        .detach();
                    }
                    cx.on_next_frame(w, Trial::poll);
                    Trial {
                        field: field(cx, handles[0].clone(), "".into()),
                        handles,
                        actions: [0; 3],
                        edits: 0,
                        replaced: 0,
                        change: 0,
                        tick: 0,
                        last: String::new(),
                    }
                })
            },
        )
        .detach_and_log_err(cx);
        cx.activate(true);
    });
}
