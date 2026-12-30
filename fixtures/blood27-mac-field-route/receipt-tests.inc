
// Appended only for staged profiles with the synthetic clock in clock.patch.
priv const HOLD: i32 = 1
priv const CHECK_HELD: i32 = 2
priv const DISPLAY: i32 = 4
priv const DROP: i32 = 5
priv const NEW_LAYER: i32 = 6
priv const NEW_DEVICE: i32 = 12
priv const REJECT_ARM: i32 = 13
priv const CHECK_REJECTED: i32 = 14

priv fn Probe.redraw(mut p: Probe) needs { ui.WindowHost, ui.MacReceiptHost } {
    p.send(HOLD)
    p.q.sampled = true
    p.runner.invalidate(ui.app.MAIN)
    p.turn()
    p.send(CHECK_HELD)
}

priv fn Probe.resolve(mut p: Probe, outcome: i32) needs { ui.WindowHost, ui.MacReceiptHost } {
    p.send(outcome)
    p.turn()
    p.turn()
}

test "a focused field retains ordered repeated and composed commits through a status redraw" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        let field = p.route()
        p.redraw()
        assert p.route() == field
        p.send(INSERT_R)
        p.send(INSERT_R)
        p.turn()
        p.send(CHECK_HELD)
        p.send(MARK)
        p.turn()
        p.send(CHECK_HELD)
        p.send(COMPOSE)
        p.turn()
        p.send(CHECK_HELD)
        p.resolve(DISPLAY)
        p.check_ime(false)
        assert field is .Some(before) && p.route() is .Some(after) && before.target == after.target
        let _ = dbg("settled edits=${p.q.history.len()} query=${p.q.text}")
        p.send(FRESH)
        p.turn()
        p.check_ime(false)
        let _ = dbg("after fresh edits=${p.q.history.len()} query=${p.q.text}")
        assert p.q.history.len() == 4u64 && p.q.text == "rré👩‍💻!"
        assert p.q.history[0] == "r" && p.q.history[1] == "rr" && p.q.history[2] == "rré👩‍💻"
    }
}

test "a rejected receipt or a new layer or device retires the old commit without consuming the next one" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for outcome in [DROP, NEW_LAYER, NEW_DEVICE] {
            let p = Probe.open()
            defer p.runner.close()
            p.redraw()
            p.send(INSERT_R)
            p.send(CHECK_HELD)
            p.resolve(outcome)
            p.check_ime(false)
            assert p.q.history.len() == 0u64 && p.q.text == ""
            p.send(FRESH)
            p.turn()
            assert p.q.history.len() == 1u64 && p.q.text == "!"
            p.check_ime(false)
        }
    }
}

test "an old native commit cannot mutate a replaced draft or reactivate a retired or read only field" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for mode in 0u64..3u64 {
            let p = Probe.open()
            defer p.runner.close()
            p.q.text = "old"
            p.runner.invalidate(ui.app.MAIN)
            p.turn()
            let .Some(original) = p.route() else { assert false; return }
            p.send(INSERT_R)
            if mode == 0u64 { p.q.text = "new" }
            if mode == 1u64 { p.q.locked = true }
            if mode == 2u64 { p.q.retired = true }
            p.redraw()
            p.resolve(DISPLAY)
            p.check_ime(false)
            assert p.q.history.len() == 0u64 && p.q.other == ""
            if mode == 0u64 {
                let .Some(replaced) = p.route() else { assert false; return }
                assert replaced.target == original.target && replaced.text_rev != original.text_rev
                assert p.q.text == "new"
                p.send(FRESH)
                p.turn()
                assert p.q.history.len() == 1u64 && p.q.text == "new!"
            } else {
                assert p.q.text == "old"
                if mode == 2u64 { assert p.route().is_none() }
            }
        }
    }
}

priv fn finish_marked(code: i32, expected: str, edits: u64) -> bool needs { ui.WindowHost, ui.MacReceiptHost } {
    let p = Probe.open()
    defer p.runner.close()
    p.send(MARK)
    p.turn()
    p.check_ime(true)
    p.turn()
    p.redraw()
    p.send(code)
    p.turn()
    p.send(CHECK_HELD)
    p.resolve(DISPLAY)
    let .Some(slot) = p.runner.take_slot(0u64) else { return false }
    let empty: [u8; 0] = []
    assert ui.WindowHost.ime_preedit(slot.sh.host_handle(), mut empty) == 0u64
    let marked = slot.session.scene.eph.preedit.is_some()
    p.runner.restore_slot(0u64, move slot)
    let accepted = p.q.history.len()
    p.send(FRESH)
    p.turn()
    p.check_ime(false)
    let _ = dbg("native=false scene=${marked} edits=${accepted} after fresh=${p.q.text}")
    accepted == edits && p.q.history.len() == edits + 1u64 && p.q.text == expected && !marked
}

test "explicit empty preedit without insertion cancels pending composition" {
    provide { ui.WindowHost, ui.MacReceiptHost } { assert finish_marked(CLEAR, "!", 0u64) }
}

test "unmark during status redraw accepts the active candidate before fresh text" {
    provide { ui.WindowHost, ui.MacReceiptHost } { assert finish_marked(UNMARK, "candidate!", 1u64) }
}

test "blur retires the pending receipt before a queued commit" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.redraw()
        p.post(ui.engine.EV_BLUR, 0)
        p.send(INSERT_R)
        p.turn()
        p.resolve(DISPLAY)
        p.check_ime(false)
        let .Some(info) = p.runner.window(ui.app.MAIN) else { assert false; return }
        assert !info.focused && p.q.history.len() == 0u64
        assert p.q.text == "" && p.q.other == ""
    }
}

test "a queued native commit cannot cross a programmatic focus transfer" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open(true)
        defer p.runner.close()
        p.send(INSERT_R)
        assert p.runner.send(mut p.q, ui.app.MAIN, Edit { value: "" }, |mut _q, move _msg, mut cmds| {
            cmds.focus(ui.key("root").child("second"))
        })
        p.turn()
        p.turn()
        p.check_ime(false)
        assert p.route().is_none() && p.route("second").is_some()
        let _ = dbg("transferred edits=${p.q.history.len()} other=${p.q.other}")
        assert p.q.history.len() == 0u64 && p.q.other == ""
        p.send(FRESH)
        p.turn()
        assert p.q.history.len() == 1u64 && p.q.other == "!"
    }
}

test "failed receipt arming cannot authorize a commit and a new display admits fresh input" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.send(REJECT_ARM)
        p.q.sampled = true
        p.runner.invalidate(ui.app.MAIN)
        p.turn()
        p.send(CHECK_REJECTED)
        p.send(INSERT_R)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 0u64
        p.runner.invalidate(ui.app.MAIN)
        p.turn()
        p.send(FRESH)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.text == "!"
    }
}
