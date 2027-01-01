namespace autofit_preferred27

fn plan(preferred:f32,mode:u8)->ui.GridPlan {
    ui.GridPlan{columns:[ui.GridColumn{min:preferred,fraction:1.0}],max_fit:.Some(4u64)}
}
