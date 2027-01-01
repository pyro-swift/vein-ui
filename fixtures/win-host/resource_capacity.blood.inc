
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
