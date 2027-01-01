
test "strict executed frame keeps the retired texture until exact completion or removal" {
    for unfenced in [false,true] {
        let .Some(pool)=vein_ui_engine.NativeResourcePool.open(3u64,2u64,4u64,10u64,100u64,91u64) else {assert false;return}
        defer close_test_pool(move pool)
        let image=vein_ui_engine.NativeImageKey {owner:91u64,device_gen:10u64,slot:1u32,incarnation:1u64}
        let .Ok(lease)=pool.acquire(image,32u32,32u32) else {assert false;return}
        let stamp=ui.authority.Stamp {window:7u64,rev:1u64}
        let .Ok(f)=pool.reserve_gpu_frame(stamp,1u64,[lease]) else {assert false;return}
        let p=StrictFrame {key:[10u64,91u64,4u64,100u64,7u64,1u64,1u64],flight:.Some(f)}
        assert pool.retire(lease) is .Ok(_)
        assert reconcile_frame(mut p,mut pool,91u64,test_record(4u64,0u64))==.Pending
        assert reconcile_frame(mut p,mut pool,91u64,test_record(5u64,0u64))==.Blocked
        assert pool.peek_release() is .None
        let pending=if unfenced {test_record(7u64,0u64)} else {test_record(6u64,12u64)}
        assert reconcile_frame(mut p,mut pool,91u64,pending)==.Pending
        assert reconcile_frame(mut p,mut pool,91u64,test_record(8u64,13u64))==.Blocked
        assert pool.peek_release() is .None && pool.stats().in_flight_count==1u64
        let terminal=if unfenced {test_record(9u64,0u64)} else {test_record(8u64,12u64)}
        let expected=if unfenced {WinStrictProgress.Removed} else {WinStrictProgress.Retired}
        assert reconcile_frame(mut p,mut pool,91u64,terminal)==expected
        let .Some(ticket)=pool.peek_release() else {assert false;return}
        assert ticket.lease==lease && ticket.key==image
        let stale=vein_ui_engine.NativeImageKey {incarnation:2u64,..image}
        assert !pool.ack_release(ticket,stale,.Released)
        assert pool.ack_release(ticket,image,.Released)
        assert reconcile_frame(mut p,mut pool,91u64,terminal)==expected
        assert pool.peek_release() is .None && !pool.ack_release(ticket,image,.Released)
        assert pool.stats().allocated_total==1u64 && pool.stats().reclaimed_total==1u64
    }
}
