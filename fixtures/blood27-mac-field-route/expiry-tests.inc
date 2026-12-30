
priv const RECEIPT_CLOCK: u32 = 289u32
priv const SAVE_HELD: i32 = 16
priv const CHECK_ORIGINAL: i32 = 17
priv const REPLAY_EXPIRED: i32 = 18
priv const CHECK_REPLAYED: i32 = 19
priv const CHECK_NO_RETRY: i32 = 20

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

test "a queued commit tied with the new draft display cannot cross the binding change" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for advance in [true, false] {
            let p = Probe.open()
            defer p.runner.close()
            p.post(RECEIPT_CLOCK, 0)
            defer { p.post(RECEIPT_CLOCK, -1) }
            if !advance { p.send(COMPOSE) }
            p.redraw_with_commit(true)
            assert p.q.text == "" && p.q.other == "" && p.q.history.len() == 0u64
            if advance { p.post(RECEIPT_CLOCK, 1) }
            p.send(FRESH)
            p.turn()
            p.check_ime(false)
            assert p.q.text == "" && p.q.other == "!" && p.q.history.len() == 1u64
        }
    }
}

test "independent repeats and the next candidate survive a single clock instant during redraw" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.post(RECEIPT_CLOCK, 0)
        defer { p.post(RECEIPT_CLOCK, -1) }
        p.redraw()
        p.send(INSERT_R)
        p.send(INSERT_R)
        p.send(MARK)
        p.poll_held()
        p.resolve(DISPLAY)
        assert p.q.history.len() == 2u64 && p.q.history[0] == "r" && p.q.history[1] == "rr"
        p.check_ime(true)
        p.send(COMPOSE)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 3u64 && p.q.text == "rré👩‍💻"
    }
}

priv fn Probe.displayed_edit(mut p: Probe) -> Option<ui.authority.Stamp> {
    let slot = p.runner.take_slot(0u64)?
    defer p.runner.restore_slot(0u64, move slot)
    let pick = slot.session.scene.control(ui.key("root").child("search"))?
    .Some(pick.stamp)
}

test "a receipt read late preserves its frame and only a timely display keeps the edit" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for timely in [true, false] {
            let p = Probe.open()
            defer p.runner.close()
            p.post(RECEIPT_CLOCK, 0)
            defer { p.post(RECEIPT_CLOCK, -1) }
            p.redraw()
            p.send(SAVE_HELD)
            let before = p.displayed_edit()
            assert before.is_some()
            p.send(INSERT_R)
            p.send(MARK)
            p.poll_held()
            p.post(RECEIPT_CLOCK, 500000000)
            if timely { p.send(DISPLAY) }
            p.post(RECEIPT_CLOCK, 1)
            if !timely { p.send(DISPLAY) }
            p.turn()
            p.send(CHECK_NO_RETRY)
            assert p.displayed_edit() is .Some(after) && before != .Some(after)
            if timely {
                assert p.q.history.len() == 1u64 && p.q.text == "r"
                p.check_ime(true)
            } else {
                p.fresh_only()
            }
        }
    }
}

test "a suspended preedit cannot borrow the next candidate at the same instant" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for replaced in [false, true] {
            let p = Probe.open()
            defer p.runner.close()
            p.schedule("")
            p.post(RECEIPT_CLOCK, 0)
            defer { p.post(RECEIPT_CLOCK, -1) }
            p.send(MARK)
            let pump = p.runner.poll_and_begin_route()
            if replaced {
                p.send(CLEAR)
                p.send(MARK)
            }
            p.resume_timer(move pump)
            let .Some(slot) = p.runner.take_slot(0u64) else { assert false; return }
            assert slot.session.scene.eph.preedit.is_some() == !replaced
            p.runner.restore_slot(0u64, move slot)
            p.turn()
            p.check_ime(true)
            p.send(COMPOSE)
            p.turn()
            p.check_ime(false)
            assert p.q.history.len() == 1u64 && p.q.text == "é👩‍💻"
        }
    }
}
