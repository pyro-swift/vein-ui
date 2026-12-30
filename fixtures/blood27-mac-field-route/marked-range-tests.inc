
priv const RANGE_MARK_R: u32 = 4u32

test "unmark replaces the requested span even with the caret at the end" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("old")
        p.range_input(RANGE_MARK_R, 0, 1)
        p.turn()
        p.check_ime(true)
        p.turn()
        p.send(UNMARK)
        p.turn()
        p.check_ime(false)
        let _ = dbg("marked range 0..1 edits=${p.q.history.len()} query=${p.q.text}")
        assert p.q.history.len() == 1u64 && p.q.text == "rld"
    }
}

test "a partial marked update cancels without treating its relative range as committed storage" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("old")
        p.range_input(RANGE_MARK_R, 0, 1)
        p.send(MARK)
        p.turn()
        p.check_ime(true)
        p.turn()
        p.range_input(RANGE_MARK_R, 1, 1)
        p.send(UNMARK)
        p.send(FRESH)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.text == "old!"
    }
}

test "both implicit acceptances retain the original span and complete payload through a held redraw" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for acceptance in [UNMARK, COMPOSE] {
            let p = Probe.open()
            defer p.runner.close()
            p.range_value("😀é👩‍💻尾")
            p.redraw()
            p.range_input(RANGE_MARK_R, 4, 5)
            p.range_input(RANGE_MARK, 0, 0) // NSNotFound updates the whole mark.
            p.turn()
            p.send(CHECK_HELD)
            p.send(acceptance)
            p.send(FRESH)
            p.turn()
            p.send(CHECK_HELD)
            assert p.q.history.len() == 0u64 && p.q.text == "😀é👩‍💻尾"
            p.resolve(DISPLAY)
            p.check_ime(false)
            assert p.q.history.len() == 2u64
            if acceptance == UNMARK {
                assert p.q.history[0] == "😀é注尾" && p.q.text == "😀é注!尾"
            } else {
                assert p.q.history[0] == "😀éé👩‍💻尾" && p.q.text == "😀éé👩‍💻!尾"
            }
        }
    }
}

test "cancelled and consumed spans do not leak into new implicit marks or reused commit slots" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("old")
        p.range_input(RANGE_MARK_R, 0, 1)
        p.send(CLEAR)
        p.send(MARK)
        p.send(UNMARK)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.text == "oldcandidate"
        p.turn()
        p.range_input(RANGE_MARK_R, 0, 1)
        p.send(UNMARK)
        p.turn()
        assert p.q.history.len() == 2u64 && p.q.text == "rldcandidate"
        p.turn()
        // Advance the 16-entry inline FIFO until the next mark uses the ranged slot again.
        for _ in 0u64..15u64 { p.send(FRESH) }
        p.turn()
        p.turn()
        p.send(MARK)
        p.send(UNMARK)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 18u64 && p.q.text == "r!!!!!!!!!!!!!!!candidateldcandidate"
    }
}

test "a whole mark update is relative while explicit insertText can override the receiver span" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for acceptance in [UNMARK, INSERT_R, REPLACE] {
            let p = Probe.open()
            defer p.runner.close()
            p.range_value("old")
            p.range_input(RANGE_MARK_R, 2, 1)
            p.send(MARK)
            p.range_input(RANGE_MARK_R, 0, 9)
            p.send(acceptance)
            p.turn()
            p.check_ime(false)
            assert p.q.history.len() == 1u64
            if acceptance == REPLACE { assert p.q.text == "rld" } else { assert p.q.text == "olr" }
        }
    }
}

test "malformed marked spans drain without splitting graphemes or stranding fresh input" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for held in [false, true] {
            let p = Probe.open()
            defer p.runner.close()
            p.range_value("😀é👩‍💻尾")
            if held { p.redraw() }
            for acceptance in [UNMARK, INSERT_R] {
                p.range_input(RANGE_MARK_R, 1, 1) // Inside a surrogate pair.
                p.send(acceptance)
                p.range_input(RANGE_MARK_R, 2, 1) // Ends before the combining mark.
                p.send(acceptance)
                p.range_input(RANGE_MARK_R, 4, 3) // Inside the joined emoji.
                p.send(acceptance)
                p.range_input(RANGE_MARK_R, 2, -1) // NSUIntegerMax.
                p.send(acceptance)
            }
            p.send(FRESH)
            p.turn()
            if held {
                p.send(CHECK_HELD)
                assert p.q.history.len() == 0u64
                p.resolve(DISPLAY)
            }
            p.check_ime(false)
            assert p.q.history.len() == 1u64 && p.q.text == "😀é👩‍💻尾!"
        }
    }
}

test "a rebound equal draft cannot inherit the prior mark or its replacement span" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("old")
        p.range_input(RANGE_MARK_R, 0, 1)
        p.turn()
        p.check_ime(true)
        p.turn()
        p.q.other = "old"
        p.q.rebound = true
        p.runner.invalidate(ui.app.MAIN)
        p.turn()
        assert p.route() is .Some(route) && route.binding_generation == 2u64
        p.check_ime(false)
        p.send(UNMARK)
        p.send(MARK)
        p.send(INSERT_R)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.text == "old" && p.q.other == "oldr"
    }
}

test "an unbound mark cannot redirect the next implicit insertion" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open(false, 0u64)
        defer p.runner.close()
        p.range_value("old")
        p.range_input(RANGE_MARK_R, 0, 1)
        p.send(INSERT_R)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.text == "oldr"
    }
}
