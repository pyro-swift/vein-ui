#[derive(Default)]
struct List(usize);

impl List {
    fn rows(&self) -> impl Iterator<Item = (usize, String)> {
        let (start, count, selected, value) = STEPS[self.0];
        (start + 1..=start + count).map(move |key| {
            let marker = if selected == key { ">" } else { "-" };
            (key, format!("{marker} Row {key:05}  Value {value}"))
        })
    }

    fn press(&mut self, key: usize) {
        if let Some(next) = STEPS.get(self.0 + 1) {
            if next.2 == STEPS[self.0].2 || next.2 == key {
                self.0 += 1;
            }
        }
    }
}
