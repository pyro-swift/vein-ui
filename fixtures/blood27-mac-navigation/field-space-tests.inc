
@derive(Copy, Eq)
priv enum Handler { None, Binding, Scope, Input }

// Only these cases opt into field Space. The original ordered tests run unchanged.
priv fn Probe.space_field(generation: u64 = 1u64) -> Probe needs { ui.WindowHost, ui.MacReceiptHost } {
    let p = Probe.open(false, generation)
    p.q.space = true
    p.refresh()
    move p
}

priv fn Probe.refresh(mut p: Probe) needs { ui.WindowHost, ui.MacReceiptHost } {
    p.runner.invalidate(ui.app.MAIN)
    p.turn()
}

priv fn Probe.space_key(mut p: Probe, mods: u32 = 0u32) needs { ui.WindowHost } {
    assert p.runner.with_window(ui.app.MAIN, |mut w| {
        assert w.post_event(ui.engine.EV_KEY, mods, ui.engine.HOST_KEY_SPACE, 49)
    })
}

test "plain field Space survives a status receipt once per key and keeps mixed input in order" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for poll in [false, true] {
            let p = Probe.space_field()
            defer p.runner.close()
            p.redraw()
            p.space_key()
            if poll { p.poll_held() }
            p.send(INSERT_R)
            p.space_key()
            p.space_key(ui.engine.MOD_REPEAT)
            p.send(COMPOSE)
            if poll { p.poll_held() }
            p.resolve(DISPLAY)
            p.check_ime(false)
            let _ = dbg("field Space edits=${p.q.history.len()} value=[${p.q.text}]")
            assert p.q.text == " r  é👩‍💻" && p.q.history.len() == 5u64
            assert p.q.history[0] == " " && p.q.history[1] == " r"
            assert p.q.history[2] == " r " && p.q.history[3] == " r  "
            assert p.q.history[4] == p.q.text && p.q.other == ""
        }
    }
}

test "field Space needs both opt ins and rejects modified keys and handlers across redraw" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for mode in [Handler.None, Handler.Binding, Handler.Input, Handler.Scope] {
            let p = Probe.space_field(if mode == .None { 0u64 } else { 1u64 })
            defer p.runner.close()
            p.q.handler = mode
            p.refresh()
            p.redraw()
            p.space_key()
            p.poll_held()
            p.resolve(DISPLAY)
            assert p.q.history.len() == 0u64
            p.space_key()
            p.turn()
            assert p.q.history.len() == 1u64
            match mode {
                .None | .Scope => assert p.q.text == " " && p.q.other == ""
                .Binding => assert p.q.other == "binding"
                .Input => assert p.q.other == "input"
            }
        }
        let strict = Probe.open()
        defer strict.runner.close()
        strict.redraw()
        strict.space_key()
        strict.resolve(DISPLAY)
        strict.fresh_only()
        let modified = Probe.space_field()
        defer modified.runner.close()
        modified.redraw()
        modified.space_key(ui.engine.mac_mod_bits(ui.Mods { shift: true }))
        modified.resolve(DISPLAY)
        modified.fresh_only()
    }
}

test "field Space never authorizes a pending button Space or Enter" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for key in [ui.engine.HOST_KEY_SPACE, ui.engine.HOST_KEY_ENTER] {
            for move_focus in [false, true] {
                let p = Probe.space_field()
                defer p.runner.close()
                p.q.button = true
                p.refresh()
                if !move_focus {
                    p.focus("button")
                    p.turn()
                }
                p.redraw()
                p.post(ui.engine.EV_KEY, key)
                p.poll_held()
                if move_focus { p.focus("button") }
                p.resolve(DISPLAY)
                assert p.q.history.len() == 0u64 && p.route().is_none()
                p.post(ui.engine.EV_KEY, key)
                p.turn()
                assert p.q.text == "" && p.q.other == "action" && p.q.history.len() == 1u64
            }
        }
    }
}

test "field Space cannot cross a marked text session or consume the next commit" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for settled in [false, true] {
            let p = Probe.space_field()
            defer p.runner.close()
            if settled {
                p.send(MARK)
                p.turn()
                p.turn()
                p.check_ime(true)
            }
            p.redraw()
            if !settled { p.send(MARK) }
            p.space_key()
            p.poll_held()
            p.resolve(DISPLAY)
            p.check_ime(true)
            assert p.q.history.len() == 0u64
            p.send(COMPOSE)
            p.turn()
            p.check_ime(false)
            assert p.q.history.len() == 1u64 && p.q.text == "é👩‍💻"
        }
    }
}

test "field Space between a mark and its cancellation is refused even after coalescing" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.space_field()
        defer p.runner.close()
        p.redraw()
        p.send(MARK)
        p.space_key()
        p.send(CLEAR)
        p.resolve(DISPLAY)
        p.fresh_only()
    }
}

@derive(Copy, Eq)
priv enum SpaceChange { Rebind, Disable, Retire, Lock, Overlay, Position, Handler, OptOut, Return }

test "field Space cannot follow a new binding handler position overlay or focus round trip" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for change in [SpaceChange.Rebind, SpaceChange.Disable, SpaceChange.Retire, SpaceChange.Lock,
                       SpaceChange.Overlay, SpaceChange.Position, SpaceChange.Handler, SpaceChange.OptOut, SpaceChange.Return] {
            let p = Probe.space_field()
            defer p.runner.close()
            p.q.button = true
            p.refresh()
            p.redraw()
            p.space_key()
            p.poll_held()
            match change {
                .Rebind => p.q.rebound = true
                .Disable => p.q.disabled = true
                .Retire => p.q.retired = true
                .Lock => p.q.locked = true
                .Overlay => p.q.scrim = true
                .Position => p.q.reorder = true
                .Handler => p.q.handler = .Binding
                .OptOut => p.q.space = false
                .Return => {
                    p.focus("button")
                    p.focus("search")
                }
            }
            p.runner.invalidate(ui.app.MAIN)
            p.resolve(DISPLAY)
            assert p.q.history.len() == 0u64 && p.q.text == "" && p.q.other == ""
            if change == .Rebind || change == .Handler {
                p.space_key()
                p.turn()
                assert p.q.text == "" && p.q.history.len() == 1u64
                if change == .Rebind { assert p.q.other == " " } else { assert p.q.other == "binding" }
            } else {
                p.q.disabled = false
                p.q.retired = false
                p.q.locked = false
                p.q.scrim = false
                p.refresh()
                p.focus("search")
                p.turn()
                p.fresh_only()
            }
        }
    }
}

test "field Space is revoked by failed display blur hiding and resize before or after polling" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for poll in [false, true] {
            for outcome in [DROP, NEW_LAYER, NEW_DEVICE] {
                let p = Probe.space_field()
                defer p.runner.close()
                p.redraw()
                p.space_key()
                if poll { p.poll_held() }
                p.resolve(outcome)
                p.fresh_only()
            }
            for event in [ui.engine.EV_BLUR, ui.EV_HIDDEN, ui.engine.EV_RESIZE] {
                let p = Probe.space_field()
                defer p.runner.close()
                p.redraw()
                p.space_key()
                if poll { p.poll_held() }
                assert p.runner.with_window(ui.app.MAIN, |mut w| {
                    assert w.post_event(event, 0u32, 320 * 16, 200 * 16)
                })
                p.resolve(DISPLAY)
                assert p.q.history.len() == 0u64
                p.post(ui.engine.EV_FOCUS, 0)
                p.turn()
                p.refresh()
                if p.route().is_none() {
                    p.focus("search")
                    p.turn()
                }
                p.fresh_only()
            }
        }
    }
}

test "field Space must still belong to the same draft after a timer or interrupted turn" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.space_field()
        defer p.runner.close()
        p.schedule("new")
        p.space_key()
        p.turn()
        assert p.q.text == "new" && p.q.history.len() == 0u64
        p.turn()
        p.space_key()
        p.turn()
        assert p.q.text == "new " && p.q.history.len() == 1u64

        for changed in [false, true] {
            let waiting = Probe.space_field()
            defer waiting.runner.close()
            waiting.schedule("")
            waiting.space_key()
            waiting.send(INSERT_R)
            let pump = waiting.runner.poll_and_begin_route()
            assert pump is .On { msg, .. } && msg.timer
            waiting.runner.abort_turn()
            waiting.q.rebound = changed
            waiting.redraw()
            waiting.poll_held()
            waiting.resolve(DISPLAY)
            waiting.check_ime(false)
            if changed {
                assert waiting.q.history.len() == 0u64 && waiting.q.other == ""
                waiting.space_key()
                waiting.turn()
                assert waiting.q.other == " " && waiting.q.history.len() == 1u64
            } else {
                assert waiting.q.history.len() == 2u64 && waiting.q.history[0] == " " && waiting.q.text == " r"
            }
        }
    }
}

test "field Space cannot cross a focus change in the first callback of a held batch" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for trip in [false, true] {
            let p = Probe.space_field()
            defer p.runner.close()
            p.q.transfer = true
            p.q.return_focus = trip
            p.q.two_fields = true
            p.refresh()
            p.redraw()
            p.send(INSERT_R)
            p.space_key()
            p.send(COMPOSE)
            p.poll_held()
            p.resolve(DISPLAY)
            p.check_ime(false)
            assert p.q.history.len() == 1u64 && p.q.text == "r" && p.q.other == ""
            p.space_key()
            p.turn()
            assert p.q.history.len() == 2u64
            if trip { assert p.q.text == "r " } else { assert p.q.other == " " }
        }
    }
}

test "field Space never uses a timestamp tie to edit the replacement draft" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for changed in [false, true] {
            let p = Probe.space_field()
            defer p.runner.close()
            p.post(RECEIPT_CLOCK, 0)
            defer { p.post(RECEIPT_CLOCK, -1) }
            p.redraw()
            p.space_key()
            p.space_key(ui.engine.MOD_REPEAT)
            p.q.rebound = changed
            p.runner.invalidate(ui.app.MAIN)
            p.resolve(DISPLAY)
            if changed {
                assert p.q.history.len() == 0u64 && p.q.other == ""
                p.post(RECEIPT_CLOCK, 1)
                p.space_key()
                p.turn()
                assert p.q.other == " " && p.q.history.len() == 1u64
            } else {
                assert p.q.history.len() == 2u64 && p.q.history[0] == " " && p.q.text == "  "
            }
        }
    }
}

test "a coalesced mark cannot send a tied Space to the replacement draft" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.space_field()
        defer p.runner.close()
        p.post(RECEIPT_CLOCK, 0)
        defer { p.post(RECEIPT_CLOCK, -1) }
        p.redraw()
        p.send(MARK)
        p.space_key()
        p.send(CLEAR)
        p.q.rebound = true
        p.runner.invalidate(ui.app.MAIN)
        p.resolve(DISPLAY)
        p.check_ime(false)
        assert p.q.history.len() == 0u64 && p.q.text == "" && p.q.other == ""

        p.post(RECEIPT_CLOCK, 1)
        p.space_key()
        p.turn()
        assert p.q.history.len() == 1u64 && p.q.text == "" && p.q.other == " "
    }
}

test "field Space edits Worker0 at the admitted caret and the handler keeps fresh Enter" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.space_field()
        defer p.runner.close()
        p.q.text = "Worker0"
        p.refresh()
        p.post(ui.engine.EV_KEY, ui.engine.HOST_KEY_LEFT)
        p.turn()
        p.turn()
        p.redraw()
        p.space_key()
        p.turn()
        p.send(CHECK_HELD)
        assert p.q.history.len() == 0u64 && p.q.text == "Worker0"
        p.resolve(DISPLAY)
        assert p.q.history.len() == 1u64 && p.q.text == "Worker 0"

        // Even the opt-in cannot override the stale activation control.
        let intercepted = Probe.space_field()
        defer intercepted.runner.close()
        intercepted.q.submit = true
        intercepted.refresh()
        intercepted.redraw()
        intercepted.send(INSERT_R)
        intercepted.space_key()
        intercepted.post(ui.engine.EV_KEY, ui.engine.HOST_KEY_ENTER)
        intercepted.poll_held()
        intercepted.resolve(DISPLAY)
        assert intercepted.q.history.len() == 1u64 && intercepted.q.text == "r" && intercepted.q.other == ""
        intercepted.post(ui.engine.EV_KEY, ui.engine.HOST_KEY_ENTER)
        intercepted.turn()
        assert intercepted.q.history.len() == 2u64 && intercepted.q.other == "submitted"
    }
}
