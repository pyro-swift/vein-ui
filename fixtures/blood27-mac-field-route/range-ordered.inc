
test "the delayed comma replacement precedes a resumed mark and the next ordinary insertion" {
    provide { ui.WindowHost, ui.MacReceiptHost } {
        for poll_while_held in [false, true] {
            let p = Probe.open()
            defer p.runner.close()
            p.range_value("a😀漢1abcde尾")
            p.redraw()
            p.range_input(RANGE_COMMA, 5, 5)
            p.range_input(RANGE_MARK, 0, 0)
            if poll_while_held { p.turn() }
            p.send(CHECK_HELD)
            assert p.q.history.len() == 0u64 && p.q.text == "a😀漢1abcde尾"
            p.resolve(DISPLAY)
            assert p.q.history.len() == 1u64 && p.q.text == "a😀漢1，尾"
            p.check_ime(true)
            p.send(FRESH)
            p.turn()
            assert p.q.history.len() == 2u64 && p.q.text == "a😀漢1，!尾"
            p.check_ime(false)
        }
    }
}
