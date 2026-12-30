
test "unmark cancels an unbound mark and the following insert is ordinary text" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open(false, 0u64)
        defer p.runner.close()
        p.send(MARK)
        p.turn()
        p.check_ime(true)
        p.turn()
        p.send(UNMARK)
        p.send(UNMARK)
        p.send(FRESH)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.text == "!" && p.q.other == ""
    }
}

test "changing recipient with equal text under focus retires the active candidate before unmark" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for (generation, replacement) in [(0u64, 2u64), (1u64, 2u64), (1u64, 0u64)] {
            let p = Probe.open(false, generation)
            defer p.runner.close()
            p.send(MARK)
            p.turn()
            p.check_ime(true)
            p.turn()
            let .Some(original) = p.route() else { assert false; return }
            assert original.binding_generation == generation
            p.q.generation = replacement
            p.q.rebound = true
            p.runner.invalidate(ui.app.MAIN)
            p.turn()
            let .Some(next) = p.route() else { assert false; return }
            assert next.target == original.target && next.binding_generation == replacement
            p.check_ime(false)
            p.send(UNMARK)
            p.turn()
            p.send(UNMARK)
            p.turn()
            p.check_ime(false)
            assert p.q.history.len() == 0u64 && p.q.text == "" && p.q.other == ""
            p.send(FRESH)
            p.turn()
            p.check_ime(false)
            assert p.q.history.len() == 1u64
            if replacement == 0u64 {
                assert p.q.text == "!" && p.q.other == ""
            } else {
                assert p.q.text == "" && p.q.other == "!"
            }
        }
    }
}

test "a marked draft survives a status-only receipt and accepts exactly one later unmark" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.send(MARK)
        p.turn()
        p.check_ime(true)
        p.turn()
        let original = p.route()
        p.redraw()
        p.poll_held()
        p.check_ime(true)
        p.resolve(DISPLAY)
        assert original.is_some() && p.route() == original
        p.check_ime(true)
        p.send(UNMARK)
        p.send(UNMARK)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64 && p.q.text == "candidate"
        p.turn()
        p.send(FRESH)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 2u64 && p.q.text == "candidate!"
    }
}

// Finish the displayed frame, then allow NSTextInputClient to run before
// Runner drains any headers saved by the interrupted turn.
priv fn Probe.display_before_poll(mut p: Probe) needs { ui.WindowHost, ui.MacReceiptHost } {
    let pump = p.runner.begin_step()
    while pump is .Draw { slot } {
        let .Some(lw) = p.runner.take_slot(slot) else { assert false; return }
        draw_query(ui.app.MAIN, p.q, mut lw.session.scene.draft)
        p.runner.restore_slot(slot, move lw)
        pump = p.runner.after_step_draw()
    }
    assert pump is .Done
}

test "a rejected interrupted mark cannot discard a matching new candidate before poll" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for outcome in [DISPLAY, DROP, NEW_LAYER, NEW_DEVICE] {
            let p = Probe.open()
            defer p.runner.close()
            p.schedule("")
            p.send(MARK)
            let pump = p.runner.poll_and_begin_route()
            assert pump is .On { msg, .. } && msg.timer
            p.runner.abort_turn()
            if outcome == DISPLAY {
                p.q.generation = 3u64
                p.runner.invalidate(ui.app.MAIN)
            } else {
                p.redraw()
                p.send(outcome)
            }
            p.display_before_poll()
            assert p.route() is .Some(route) && route.binding_generation == p.q.generation
            p.send(MARK)
            p.turn()
            p.turn()
            p.check_ime(true)
            p.send(UNMARK)
            p.send(UNMARK)
            p.turn()
            p.check_ime(false)
            assert p.q.history.len() == 1u64 && p.q.text == "candidate"
            p.turn()
            p.send(FRESH)
            p.turn()
            assert p.q.history.len() == 2u64 && p.q.text == "candidate!"
        }
    }
}
