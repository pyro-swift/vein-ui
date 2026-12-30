
priv const RECEIPT_CLOCK: u32 = 289u32
priv const SAVE_HELD: i32 = 16
priv const CHECK_ORIGINAL: i32 = 17
priv const REPLAY_EXPIRED: i32 = 18
priv const CHECK_REPLAYED: i32 = 19

test "a missing receipt expires after 500 ms and its late display cannot authorize edits" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.post(RECEIPT_CLOCK, 0)
        defer { p.post(RECEIPT_CLOCK, -1) }
        p.redraw()
        p.send(SAVE_HELD)
        p.send(COMPOSE)
        p.send(MARK)

        // The deadline is exclusive. Zero-capacity reads leave both payloads intact.
        p.post(RECEIPT_CLOCK, 500000000)
        p.poll_held()
        p.send(CHECK_ORIGINAL)
        assert p.runner.with_window(ui.app.MAIN, |mut w| {
            let empty: [u8; 0] = []
            assert ui.WindowHost.ime_commit(w.host_handle(), mut empty) == 14u64
            assert ui.WindowHost.ime_preedit(w.host_handle(), mut empty) == 9u64
        })

        // Keep the retry pending. Only the expired submission reports a display.
        p.post(RECEIPT_CLOCK, 1)
        p.turn()
        p.check_ime(false)
        p.send(REPLAY_EXPIRED)
        p.send(INSERT_R)
        p.poll_held()
        p.send(CHECK_REPLAYED)
        p.post(RECEIPT_CLOCK, 1)
        p.resolve(DISPLAY)
        p.fresh_only()
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.history[0] == "!" && p.q.text == "!" && p.q.other == ""
    }
}
