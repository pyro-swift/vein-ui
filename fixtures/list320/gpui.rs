use gpui::{App, Bounds, Context, Window, WindowBounds, WindowOptions, div, prelude::*, px, size};

impl Render for List {
    fn render(&mut self, _: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        div()
            .flex()
            .flex_col()
            .size_full()
            .px(px(96.))
            .bg(gpui::rgb(0xffffff)).text_color(gpui::rgb(0x000000))
            .font_family("Arial")
            .text_size(px(14.))
            .children(self.rows().map(|(key, label)| {
                div().id(key).w_full().h(px(24.)).flex_none().child(label)
                    .on_click(cx.listener(move |state, _, _, cx| {
                        state.press(key);
                        cx.notify();
                    }))
            }).collect::<Vec<_>>())
    }
}

fn main() {
    gpui_platform::application().run(|cx: &mut App| {
        let bounds = Bounds::centered(None, size(px(720.), px(512.)), cx);
        cx.open_window(WindowOptions {
            window_bounds: Some(WindowBounds::Windowed(bounds)),
            ..Default::default()
        }, |_, cx| cx.new(|_| List::default())).detach_and_log_err(cx);
        cx.activate(true);
    });
}
