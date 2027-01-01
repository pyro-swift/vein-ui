namespace vein_mac_a11y

priv fn promote_live(mut s: vein_host_mac.MacSession) -> bool needs { ui.WindowHost, ui.MacReceiptHost } {
    let ev = [ui.engine.HostEvent { kind: 0u32, mods: 0u32, a: 0, b: 0, t_ns: 0u64 }; 32]
    if !s.step_and_present_coretext() { return false }
    assert !s.render_offscreen_snapshot()
    for _tick in 0u64..180u64 {
        let out = s.poll_receipts()
        if out is .Promoted { receipt } { return receipt.presented_ns() is .Some(_) }
        if out is .Dropped { .. } | .Unknown { .. } | .RejectedZeroTime { return false }
        let n = s.poll_events(16u64, mut ev)
        for i in 0u64..n { assert s.route_host_event(ev[i]) }
    }
    false
}
