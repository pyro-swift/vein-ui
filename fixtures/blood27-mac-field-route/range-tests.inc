
priv fn Probe.range_value(mut p: Probe, value: str) needs { ui.WindowHost, ui.MacReceiptHost } {
    p.q.text = value.clone()
    p.runner.invalidate(ui.app.MAIN)
    p.turn()
}

priv fn Probe.modified_key(mut p: Probe, mods: ui.Mods, code: i32) needs { ui.WindowHost, ui.MacReceiptHost } {
    assert p.runner.with_window(ui.app.MAIN, |mut w| {
        assert w.post_event(ui.engine.EV_KEY, ui.engine.mac_mod_bits(mods), code, 0)
    })
    p.turn()
}

test "undo restores the pre-replacement selection and a following ordinary insert uses it" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("old")
        p.modified_key(ui.Mods { shift: true }, ui.engine.HOST_KEY_LEFT)
        p.turn()
        p.send(REPLACE)
        p.turn()
        assert p.q.history.len() == 1u64 && p.q.text == "rld"
        p.turn()
        p.modified_key(ui.Mods { cmd: true }, 122) // Cmd-Z
        assert p.q.history.len() == 2u64 && p.q.text == "old"
        p.turn()
        p.send(FRESH)
        p.turn()
        let _ = dbg("ordinary insertion after undo query=${p.q.text}")
        assert p.q.history.len() == 3u64 && p.q.text == "ol!"
        p.check_ime(false)
    }
}

priv const RANGE_CJK: u32 = 0u32
priv const RANGE_JOIN: u32 = 1u32
priv const RANGE_COMMA: u32 = 2u32
priv const RANGE_MARK: u32 = 3u32

priv fn Probe.range_input(mut p: Probe, code: u32, start: i32, length: i32) needs { ui.WindowHost } {
    assert p.runner.with_window(ui.app.MAIN, |mut w| {
        assert w.post_event(288u32, code, start, length)
    })
}

test "two queued replacements address exact UTF-16 offsets after a surrogate and a combining sequence" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("😀é👩‍💻尾")
        p.range_input(RANGE_CJK, 4, 5)
        p.range_input(RANGE_COMMA, 2, 2)
        p.send(FRESH)
        assert p.runner.with_window(ui.app.MAIN, |mut w| {
            let empty: [u8; 0] = []
            let small: [u8; 1] = [42u8]
            assert ui.WindowHost.ime_commit(w.host_handle(), mut empty) == 6u64
            assert ui.WindowHost.ime_commit(w.host_handle(), mut small) == 6u64 && small[0] == 42u8
        })
        p.turn()
        assert p.q.history.len() == 3u64
        assert p.q.history[0] == "😀é漢字尾" && p.q.history[1] == "😀，漢字尾"
        assert p.q.text == "😀，!漢字尾"
        p.check_ime(false)
    }
}

test "zero width insertion that joins two emoji advances the caret past the resulting grapheme" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("👩💻tail")
        p.range_input(RANGE_JOIN, 2, 0)
        p.send(FRESH)
        p.turn()
        assert p.q.history.len() == 2u64 && p.q.history[0] == "👩‍💻tail"
        assert p.q.text == "👩‍💻!tail"
        p.check_ime(false)
    }
}

test "invalid endpoints drain only their own payload and leave selection intact across FIFO growth" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("😀é👩‍💻尾")
        p.modified_key(ui.Mods { shift: true }, ui.engine.HOST_KEY_LEFT)
        p.turn()
        for _ in 0u64..2u64 {
            p.range_input(RANGE_CJK, 1, 1) // start inside a surrogate pair
            p.range_input(RANGE_CJK, 0, 1)
            p.range_input(RANGE_CJK, 3, 0) // insertion within the combining sequence
            p.range_input(RANGE_CJK, 2, 1)
            p.range_input(RANGE_CJK, 6, 3) // start or end inside the joined emoji
            p.range_input(RANGE_CJK, 4, 3)
            p.range_input(RANGE_CJK, 10, 1)
            p.range_input(RANGE_CJK, 11, 0)
            p.range_input(RANGE_CJK, -1, 2) // NSUIntegerMax
            p.range_input(RANGE_CJK, 2, -1)
        }
        p.send(FRESH)
        p.turn()
        assert p.q.history.len() == 1u64 && p.q.text == "😀é👩‍💻!"
        p.check_ime(false)
        p.turn()
        p.send(INSERT_R)
        p.turn()
        assert p.q.history.len() == 2u64 && p.q.text == "😀é👩‍💻!r"
        p.check_ime(false)
    }
}

test "a replacement keeps its range before composition resumes in one poll" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        let p = Probe.open()
        defer p.runner.close()
        p.range_value("a😀漢1abcde尾")
        p.range_input(RANGE_COMMA, 5, 5)
        p.range_input(RANGE_MARK, 0, 0)
        p.turn()
        assert p.q.history.len() == 1u64 && p.q.text == "a😀漢1，尾"
        p.check_ime(true)
        p.turn()
        p.send(CLEAR)
        p.turn()
        p.check_ime(false)
        assert p.q.history.len() == 1u64
    }
}
