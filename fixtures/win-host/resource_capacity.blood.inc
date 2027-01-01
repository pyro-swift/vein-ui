
test "Windows texture use preflight agrees with the pinned pool for repeated and distinct handles" {
    let pool=vein_ui_engine.ResourcePool.new(3u64,2u64,1u64,10u64,100u64)
    let .Ok(a)=pool.acquire(1u32,.Image,16u32,16u32) else {assert false;return}
    let .Ok(b)=pool.acquire(2u32,.Image,16u32,16u32) else {assert false;return}
    let stamp=ui.authority.Stamp {window:7u64,rev:1u64}
    assert texture_uses_fit([],0u64)
    assert !texture_uses_fit([a],0u64)
    assert !texture_uses_fit([a,a,b],pool.stats().max_uses)
    assert pool.submit_frame(stamp,1u64,[a,a,b]) is .Err(.CapacityExhausted)
    assert pool.stats().in_flight_count==0u64
    assert texture_uses_fit([a,a],pool.stats().max_uses)
    assert pool.submit_frame(stamp,1u64,[a,a]) is .Ok(_)
    assert pool.stats().in_flight_count==1u64
}

test "Windows resource owner requires both the logical window and current native binding" {
    let tree=vein_ui_engine.Tree.open(16u64,100.0,80.0)
    let id=tree.window_id()
    let s=WinSession {tree:move tree,window:ui.Window.headless(ui.tokens.Theme.Dark),
        host_handle:11u64,window_id:id,device_gen:2u64,layer_gen:3u64}
    let br=WinResourceBridge.open_for(s,4u64,1u64,2u64)
    assert br.owns_session(s)
    s.host_handle=12u64
    assert !br.owns_session(s)
    assert br.can_present(s) is .Err(.WrongWindow)
    assert !br.enable_backing_gauge(s,true)
    s.host_handle=11u64
    s.window_id=id+1u64
    assert br.can_present(s) is .Err(.WrongWindow)
    assert !br.owns_session(s)
    s.window_id=id
    assert br.owns_session(s)
    let WinSession {tree:owned,..}=move s
    vein_ui_engine.Tree.close(move owned)
}

test "Windows visibility waits for both a pending receipt and an unsettled resource flight" {
    provide { ui.WindowHost } {
        let tree=vein_ui_engine.Tree.open(16u64,100.0,80.0)
        let id=tree.window_id()
        let s=WinSession {tree:move tree,window:ui.Window.headless(ui.tokens.Theme.Dark),
            host_handle:11u64,window_id:id,device_gen:2u64,layer_gen:3u64}
        let br=WinResourceBridge.open_for(s,4u64,1u64,2u64)
        let stamp=ui.authority.Stamp {window:id,rev:1u64}
        s.pending=.Some(PendingWinReceipt {host_handle:11u64,window_id:id,device_gen:2u64,
            layer_gen:3u64,stamp,submit_serial:1u64,onscreen:true})
        assert br.is_gpu_busy(s)
        assert s.pending_receipt() is .Some(p) && p.submit_serial==1u64
        s.pending=.None
        let .Ok(lease)=br.pool.acquire(1u32,.Image,16u32,16u32) else {assert false;return}
        assert br.pool.submit_frame(stamp,2u64,[lease]) is .Ok(_)
        assert br.pool.retire(lease) is .Ok(_)
        let held=br.stats()
        assert held.pool.retired_pending_count==1u64 && held.pool.in_flight_count==1u64
        assert br.is_gpu_busy(s)
        assert br.stats().pool==held.pool && br.stats().suspends==0u64
        assert br.pool.settle_receipt(vein_ui_engine.FrameReceipt {
            host_handle:11u64,device_gen:2u64,layer_gen:3u64,stamp,submit_serial:2u64,status:.Dropped
        }) is .Ok(_)
        assert br.pool.reclaim_one() is .Some(_)
        assert !br.is_gpu_busy(s)
        let WinSession {tree:owned,..}=move s
        vein_ui_engine.Tree.close(move owned)
    }
}
