
test "Windows IME geometry waits for the restored field to be confirmed" {
    let tree=vein_ui_engine.Tree.open(32u64,320.0,180.0)
    let id=tree.window_id()
    let s=WinSession {tree:move tree,window:ui.Window.headless(ui.tokens.Theme.Dark),
        host_handle:11u64,window_id:id,device_gen:2u64,layer_gen:3u64}
    defer close_ime_fixture(move s)
    let shell=ui.FakeShell {}
    let entry=vein_ui_engine.group_id("entry")
    s.tree.commit_nodes(0u64,[
        vein_ui_engine.Node {key:"entry",kind:.Field {label:"Name",value:"kept"},layout:ui.Box.fixed(200.0,36.0)}
    ],mut shell,ui.OutlineText {})?
    let .Some(initial)=s.tree.prepared_stamp() else { assert false; return }
    let first=ui.authority.Submission {stamp:initial,device_gen:2u64,fence:1u64}
    assert s.tree.submit_present(first) && s.tree.confirm_present(first,.Displayed)
    s.tree.input(.Focus {id:entry})
    let _=s.tree.step_frame(mut shell,ui.OutlineText {})
    let .Some(focused)=s.tree.prepared_stamp() else { assert false; return }
    let next=ui.authority.Submission {stamp:focused,device_gen:2u64,fence:2u64}
    assert s.tree.submit_present(next) && s.tree.confirm_present(next,.Displayed)
    assert s.ime_cursor_rect() is .Some(_)
    assert s.tree.set_environment(vein_ui_engine.Environment {visible:false,..s.environment()})
    assert s.ime_cursor_rect() is .None && s.presented_ime_cursor_rect() is .Err(_)
    assert s.tree.set_environment(vein_ui_engine.Environment {visible:true,..s.environment()})
    let _=s.tree.step_frame(mut shell,ui.OutlineText {})
    let .Some(restored)=s.tree.prepared_stamp() else { assert false; return }
    let last=ui.authority.Submission {stamp:restored,device_gen:2u64,fence:3u64}
    assert s.tree.submit_present(last)
    assert s.ime_cursor_rect() is .None && s.presented_ime_cursor_rect() is .Err(_)
    assert s.tree.confirm_present(last,.Displayed)
    assert s.focused()==entry && s.value_of(entry)==.Some("kept")
    assert s.ime_cursor_rect() is .Some(_) && s.presented_ime_cursor_rect() is .Ok(_)
}

priv fn close_ime_fixture(move s: WinSession) {
    let WinSession {tree:owned,..}=move s
    vein_ui_engine.Tree.close(move owned)
}
