
// The synthetic receipt can be resolved either before or after Runner polls.
priv fn Probe.focus(mut p: Probe, key: str) needs { ui.WindowHost } {
    assert p.runner.send(mut p.q, ui.app.MAIN, Edit { value: "" }, |mut _q, move _msg, mut cmds| {
        cmds.focus(ui.key("root").child(key))
    })
}

priv fn Probe.fresh_only(mut p: Probe) needs { ui.WindowHost, ui.MacReceiptHost } {
    assert p.q.text == "" && p.q.other == "" && p.q.history.len() == 0u64
    p.check_ime(false)
    p.send(FRESH)
    p.turn()
    assert p.q.history.len() == 1u64 && p.q.text == "!" && p.q.other == ""
    p.check_ime(false)
}

test "focus transfer revokes queued edits even on returning to the same displayed target" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        // The first accepted callback moves focus before Runner decodes the second.
        for trip in [false, true] {
            let first = Probe.open(true)
            defer first.runner.close()
            first.q.transfer = true
            first.q.return_focus = trip
            first.send(INSERT_R)
            first.send(COMPOSE)
            first.turn()
            first.check_ime(false)
            assert first.q.history.len() == 1u64 && first.q.text == "r" && first.q.other == ""
            first.turn()
            assert first.route(if trip { "search" } else { "second" }).is_some()
            first.send(FRESH)
            first.turn()
            assert first.q.history.len() == 2u64
            if trip { assert first.q.text == "r!" } else { assert first.q.other == "!" }
        }
        for poll in [false, true] {
            let p = Probe.open(true)
            defer p.runner.close()
            p.redraw()
            p.send(COMPOSE)
            if poll { p.poll_held() }
            p.focus("second")
            assert p.route("second").is_some()
            p.focus("search")
            p.resolve(DISPLAY)
            assert p.route().is_some()
            p.fresh_only()
        }
    }
}

// clock.patch withholds the ordinary notification for this one headless blur.
priv fn Probe.blur_without_notification(mut p: Probe) needs { ui.WindowHost } {
    assert p.runner.with_window(ui.app.MAIN, |mut w| {
        assert !w.post_event(ui.engine.EV_BLUR, 0u32, 287, 0)
    })
}

test "a pending edit cannot outlive blur even if the receipt arrives before the next poll" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for poll in [false, true] {
            let p = Probe.open()
            defer p.runner.close()
            p.redraw()
            p.send(COMPOSE)
            if poll { p.poll_held() }
            p.post(ui.engine.EV_BLUR, 0)
            p.resolve(DISPLAY)
            assert p.q.history.len() == 0u64
            p.post(ui.engine.EV_FOCUS, 0)
            p.turn()
            if p.route().is_none() { p.focus("search") }
            p.runner.invalidate(ui.app.MAIN)
            p.turn()
            p.fresh_only()

            // The window leaves and regains focus between polls. The ordinary
            // blur notification is unavailable, but the field still looks identical.
            let returned = Probe.open()
            defer returned.runner.close()
            let original = returned.empty_binding()
            returned.redraw()
            returned.send(INSERT_R)
            if poll { returned.poll_held() }
            returned.blur_without_notification()
            returned.post(ui.engine.EV_FOCUS, 0)
            returned.resolve(DISPLAY)
            assert returned.q.history.len() == 0u64
            assert returned.runner.window(ui.app.MAIN) is .Some(info) && info.focused
            assert original.is_some() && returned.empty_binding() == original
            returned.fresh_only()
        }
        // A draw while away grants no editing rights. Try one character
        // either while still away or after return before the next display.
        for back in [false, true] {
            let gap = Probe.open()
            defer gap.runner.close()
            gap.blur_without_notification()
            gap.runner.invalidate(ui.app.MAIN)
            gap.turn()
            assert gap.runner.window(ui.app.MAIN) is .Some(away) && !away.focused
            if back { gap.post(ui.engine.EV_FOCUS, 0) }
            gap.send(INSERT_R)
            gap.turn()
            assert gap.q.history.len() == 0u64
            gap.check_ime(false)
            if !back { gap.post(ui.engine.EV_FOCUS, 0) }
            gap.runner.invalidate(ui.app.MAIN)
            gap.turn()
            assert gap.runner.window(ui.app.MAIN) is .Some(info) && info.focused
            gap.fresh_only()
        }
    }
}

test "unbound fields retain strict refusal during an unrelated redraw" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for poll in [false, true] {
            let p = Probe.open(false, 0u64)
            defer p.runner.close()
            p.redraw()
            p.send(INSERT_R)
            if poll { p.poll_held() }
            p.resolve(DISPLAY)
            p.fresh_only()
        }
    }
}

@derive(Copy, Eq)
priv enum Invalidation { Rebind, Replace, Disable, Retire, Lock }

priv fn reject_changed_owner(poll: bool) needs { ui.WindowHost, ui.MacReceiptHost } {
    for change in [Invalidation.Rebind, Invalidation.Replace, Invalidation.Disable, Invalidation.Retire, Invalidation.Lock] {
        let p = Probe.open()
        defer p.runner.close()
        p.redraw()
        p.send(INSERT_R)
        p.send(COMPOSE)
        if poll { p.poll_held() }
        match change {
            .Rebind => p.q.rebound = true
            .Replace => p.q.generation = 3u64
            .Disable => p.q.disabled = true
            .Retire => p.q.retired = true
            .Lock => p.q.locked = true
        }
        p.runner.invalidate(ui.app.MAIN)
        p.resolve(DISPLAY)
        p.check_ime(false)
        assert p.q.history.len() == 0u64 && p.q.text == "" && p.q.other == ""
        if change == .Rebind {
            p.send(FRESH)
            p.turn()
            assert p.q.history.len() == 1u64 && p.q.text == "" && p.q.other == "!"
        } else {
            if change != .Replace {
                assert p.route().is_none()
                p.q.disabled = false
                p.q.retired = false
                p.q.locked = false
                p.runner.invalidate(ui.app.MAIN)
                p.turn()
                p.focus("search")
                p.turn()
            }
            p.fresh_only()
        }
    }
}

test "replacement or disabled editing revokes buffered native input before the first poll" {
    provide { ui.WindowHost, ui.MacReceiptHost } { reject_changed_owner(false) }
}

test "replacement or disabled editing revokes native input polled while held" {
    provide { ui.WindowHost, ui.MacReceiptHost } { reject_changed_owner(true) }
}

test "a held commit cannot grant stale Enter or Space the right to edit or submit" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.q.submit = true
        p.runner.invalidate(ui.app.MAIN)
        p.turn()
        p.redraw()
        p.send(INSERT_R)
        p.post(ui.engine.EV_KEY, ui.engine.HOST_KEY_SPACE)
        p.post(ui.engine.EV_KEY, ui.engine.HOST_KEY_ENTER)
        p.poll_held()
        p.resolve(DISPLAY)
        assert p.q.history.len() == 1u64 && p.q.text == "r" && p.q.other == ""
        p.post(ui.engine.EV_KEY, ui.engine.HOST_KEY_ENTER)
        p.turn()
        assert p.q.history.len() == 2u64 && p.q.other == "submitted"
    }
}

test "failure discards both buffered and already routed marks before a late unmark" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for outcome in [DROP, NEW_LAYER, NEW_DEVICE] {
            for routed in [false, true] {
                let p = Probe.open()
                defer p.runner.close()
                if routed {
                    p.send(MARK)
                    p.turn()
                    p.turn()
                    p.check_ime(true)
                    p.redraw()
                } else {
                    p.redraw()
                    p.send(MARK)
                    p.poll_held()
                }
                p.resolve(outcome)
                p.check_ime(false)
                p.send(UNMARK)
                p.turn()
                p.fresh_only()
            }
        }
    }
}

priv fn Probe.schedule(mut p: Probe, value: str) needs { ui.WindowHost } {
    assert p.runner.send(mut p.q, ui.app.MAIN, Edit { value: value.clone(), timer: true }, |mut _q, move msg, mut cmds| {
        cmds.after(std.time.millis(0i64), move msg)
    })
}

test "a timer replacing the draft before decoding cannot redirect the waiting edit" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.schedule("new")
        p.send(COMPOSE)
        p.send(INSERT_R)
        p.turn()
        p.check_ime(false)
        assert p.q.text == "new" && p.q.history.len() == 0u64
        p.turn()
        p.send(FRESH)
        p.turn()
        assert p.q.text == "new!" && p.q.history.len() == 1u64
    }
}

test "a pending composed commit precedes resumed marked text" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.send(MARK)
        p.turn()
        p.check_ime(true)
        p.turn()
        p.redraw()
        p.send(CLEAR)
        p.send(COMPOSE)
        p.poll_held()
        p.send(MARK)
        p.poll_held()
        p.resolve(DISPLAY)
        p.check_ime(true)
        assert p.q.text == "é👩‍💻" && p.q.history.len() == 1u64
        p.send(CLEAR)
        p.turn()
        p.check_ime(false)
        p.turn()
        p.send(FRESH)
        p.turn()
        assert p.q.text == "é👩‍💻!" && p.q.history.len() == 2u64
    }
}

@derive(Copy, Eq)
priv enum Resume { Immediate, Pending, Dropped, Blurred }

test "interruption before decoding preserves queued edits through immediate or pending redraw" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for outcome in [Resume.Immediate, Resume.Pending, Resume.Dropped, Resume.Blurred] {
            let p = Probe.open()
            defer p.runner.close()
            p.schedule("")
            p.send(COMPOSE)
            p.send(INSERT_R)
            let pump = p.runner.poll_and_begin_route()
            assert pump is .On { msg, .. } && msg.timer
            p.runner.abort_turn()
            if outcome != .Immediate {
                p.redraw()
                p.poll_held()
                if outcome == .Blurred { p.post(ui.engine.EV_BLUR, 0) }
                p.resolve(if outcome == .Dropped { DROP } else { DISPLAY })
                if outcome != .Pending {
                    assert p.q.history.len() == 0u64
                    p.check_ime(false)
                    continue
                }
            } else {
                p.q.sampled = true
                p.runner.invalidate(ui.app.MAIN)
                p.turn()
            }
            assert p.q.history.len() == 2u64 && p.q.history[0] == "é👩‍💻" && p.q.text == "é👩‍💻r"
            p.check_ime(false)
        }
    }
}

test "rebinding equal text drops the previous undo history and selection" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.send(INSERT_R)
        p.turn()
        p.turn()
        p.post(ui.engine.EV_KEY, ui.engine.HOST_KEY_LEFT)
        p.turn()
        p.turn()
        p.q.generation = 3u64
        p.runner.invalidate(ui.app.MAIN)
        p.turn()
        assert p.runner.with_window(ui.app.MAIN, |mut w| {
            assert w.post_event(ui.engine.EV_KEY, ui.engine.mac_mod_bits(ui.Mods { cmd: true }), 122, 0)
        })
        p.turn()
        assert p.q.text == "r" && p.q.history.len() == 1u64
        p.turn()
        p.send(FRESH)
        p.turn()
        assert p.q.text == "r!" && p.q.history.len() == 2u64
    }
}

test "window hiding and resize retire waiting text even if the next display matches" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for change in [ui.EV_HIDDEN, ui.engine.EV_RESIZE] {
            for poll in [false, true] {
                let p = Probe.open()
                defer p.runner.close()
                p.redraw()
                p.send(COMPOSE)
                if poll { p.poll_held() }
                assert p.runner.with_window(ui.app.MAIN, |mut w| {
                    assert w.post_event(change, 0u32, 320 * 16, 200 * 16)
                })
                p.resolve(DISPLAY)
                assert p.q.history.len() == 0u64
                p.post(ui.engine.EV_FOCUS, 0)
                p.turn()
                p.runner.invalidate(ui.app.MAIN)
                p.turn()
                p.fresh_only()
            }
        }
    }
}

// Resume the same timer and route through Runner's normal on/draw callbacks.
priv fn Probe.resume_timer(mut p: Probe, move pump: ui.app.TurnPump<Edit>) needs { ui.WindowHost, ui.MacReceiptHost } {
    assert pump is .On { msg, .. } && msg.timer
    let next = move pump
    loop {
        match move next {
            .On { slot, msg } => {
                let sink = p.runner.begin_on_any(slot)
                edit_query(mut p.q, move msg, mut sink)
                next = p.runner.end_on_any(slot, move sink)
            }
            .Draw { slot } => {
                let .Some(lw) = p.runner.take_slot(slot) else { assert false; return }
                draw_query(ui.app.MAIN, p.q, mut lw.session.scene.draft)
                p.runner.restore_slot(slot, move lw)
                next = p.runner.after_draw()
            }
            .Done => return
            _ => { assert false; return }
        }
    }
}

test "a window blur during a timer revokes the suspended commit before dispatch" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for returned in [false, true] {
            let p = Probe.open()
            defer p.runner.close()
            p.schedule("")
            p.send(INSERT_R)
            let pump = p.runner.poll_and_begin_route()
            p.blur_without_notification()
            if returned { p.post(ui.engine.EV_FOCUS, 0) }
            p.resume_timer(move pump)
            assert p.q.history.len() == 0u64
            p.check_ime(false)
            if !returned { p.post(ui.engine.EV_FOCUS, 0) }
            p.turn()
            p.runner.invalidate(ui.app.MAIN)
            p.turn()
            p.fresh_only()
        }
    }
}
