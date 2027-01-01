#include <assert.h>
#include <stdio.h>
#include "../../host_mac/native/cpu_local_authority.h"

static CpuLocalGeometry geom(uint64_t gen) {
    return (CpuLocalGeometry){.generation=gen,.logical_w=960,.logical_h=680,.pixel_w=1920,.pixel_h=1360,.native_w_bits=UINT64_C(0x408e000000000000),.native_h_bits=UINT64_C(0x4085400000000000),.display_scale_bits=UINT64_C(0x4000000000000000),.effective_scale_bits=UINT64_C(0x4000000000000000)};
}
static CpuLocalFrame frame(uint64_t serial,uint64_t revision,uint64_t observation,uint64_t generation) {
    return (CpuLocalFrame){.host=11,.stamp={.window=22,.rev=revision},.geometry=geom(generation),.serial=serial,.backing_serial=serial,.observation=observation};
}
static CpuLocalAuthority owner(void) {
    CpuLocalAuthority a=cpu_local_open(11,22);
    assert(cpu_local_surface(&a,geom(1),true,true));
    return a;
}
static void accept(CpuLocalAuthority *a,CpuLocalFrame f) {
    assert(cpu_local_hold(a,f));
    assert(cpu_local_paint(a,f,true));
}
int main(void) {
    assert(cpu_local_open_mode(true,true,false,0)==CPU_LOCAL_OPEN_STOCK);
    assert(cpu_local_open_mode(false,true,false,0)==CPU_LOCAL_OPEN_STOCK);
    assert(cpu_local_open_mode(true,true,false,22)==CPU_LOCAL_OPEN_FIXTURE);
    assert(cpu_local_open_mode(false,true,false,22)==CPU_LOCAL_OPEN_REFUSE);
    assert(cpu_local_open_mode(true,false,false,22)==CPU_LOCAL_OPEN_REFUSE);
    assert(cpu_local_open_mode(true,true,true,22)==CPU_LOCAL_OPEN_REFUSE);
    CpuLocalAuthority a=owner();
    CpuLocalFrame f=frame(1,1,1,1);
    CpuLocalEvent old={0},fresh={0};
    assert(!cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&old)); // no accepted backing
    assert(cpu_local_hold(&a,f));
    assert(!cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&old));
    CpuLocalFrame foreign=f;foreign.host++;
    assert(!cpu_local_paint(&a,foreign,true));
    foreign=f;foreign.backing_serial++;
    assert(!cpu_local_paint(&a,foreign,true));
    assert(cpu_local_paint(&a,f,true));
    assert(!cpu_local_paint(&a,f,true)); // duplicate receipt
    assert(cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&old));
    assert(cpu_local_dispatch(&a,old,f));
    assert(!cpu_local_dispatch(&a,old,f)); // duplicate event
    assert(cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&old));
    CpuLocalFrame next=frame(2,2,2,1);
    assert(cpu_local_hold(&a,next)); // new refresh retires old click immediately
    assert(!cpu_local_dispatch(&a,old,f));
    assert(!cpu_local_paint(&a,f,true));
    assert(cpu_local_paint(&a,next,true));
    assert(!cpu_local_dispatch(&a,old,next));
    assert(cpu_local_enqueue(&a,CPU_LOCAL_KEY,&fresh));
    assert(!cpu_local_dispatch(&a,fresh,f)); // prepared/model identity wrong
    assert(!cpu_local_dispatch(&a,fresh,next));
    assert(cpu_local_enqueue(&a,CPU_LOCAL_KEY,&fresh));
    assert(cpu_local_dispatch(&a,fresh,next));
    assert(!cpu_local_enqueue(&a,CPU_LOCAL_UNSUPPORTED,&fresh));
    // Resize must retire queued events before a new paint.
    assert(cpu_local_enqueue(&a,CPU_LOCAL_SCROLL,&old));
    assert(cpu_local_surface(&a,geom(2),true,true));
    assert(!cpu_local_dispatch(&a,old,next));
    assert(!cpu_local_hold(&a,frame(3,3,3,1)));
    next=frame(3,3,3,2);accept(&a,next);
    // Blur and return: old paint cannot reactivate the route, even same dimensions.
    assert(cpu_local_enqueue(&a,CPU_LOCAL_KEY,&old));
    assert(cpu_local_surface(&a,geom(2),true,false));
    assert(!cpu_local_dispatch(&a,old,next));
    assert(cpu_local_surface(&a,geom(2),true,true));
    assert(!cpu_local_paint(&a,next,true));
    assert(!cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&fresh));
    next=frame(4,4,4,2);accept(&a,next);
    assert(cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&old));
    assert(cpu_local_hold(&a,frame(5,5,5,2)));
    assert(!cpu_local_paint(&a,frame(5,5,5,2),false)); // actual refusal
    assert(!cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&fresh));
    assert(!cpu_local_paint(&a,frame(5,5,5,2),true)); // terminal refusal sticky
    assert(!cpu_local_dispatch(&a,old,next));
    next=frame(6,6,6,2);next.backing_serial=5;accept(&a,next); // failed attempt did not install backing
    assert(cpu_local_enqueue(&a,CPU_LOCAL_POINTER,&old));
    assert(cpu_local_surface(&a,geom(2),false,true));
    assert(!cpu_local_dispatch(&a,old,next));
    assert(cpu_local_surface(&a,geom(2),true,true));
    assert(!cpu_local_hold(&a,next)); // no reuse of serial
    next=frame(7,7,7,2);accept(&a,next);
    assert(cpu_local_enqueue(&a,CPU_LOCAL_SCROLL,&old));
    CpuLocalFrame changed=next;changed.observation++;
    assert(!cpu_local_dispatch(&a,old,changed));
    assert(cpu_local_enqueue(&a,CPU_LOCAL_SCROLL,&old));
    changed=next;changed.geometry.effective_scale_bits=UINT64_C(0x3ff0000000000000);
    assert(!cpu_local_dispatch(&a,old,changed));
    // Same geometry generation cannot silently change extent.
    CpuLocalGeometry bad=geom(2);bad.native_w_bits++; // fractional size, same integer/pixel dimensions
    assert(!cpu_local_surface(&a,bad,true,true));
    assert(!cpu_local_dispatch(&a,old,next));
    assert(cpu_local_surface(&a,geom(3),true,true));
    assert(!cpu_local_hold(&a,frame(8,6,7,3))); // regressed stamp
    next=frame(8,8,8,3);accept(&a,next);
    assert(cpu_local_enqueue(&a,CPU_LOCAL_KEY,&old));
    cpu_local_close(&a);
    assert(!cpu_local_dispatch(&a,old,next));
    assert(!cpu_local_surface(&a,geom(4),true,true));
    assert(!cpu_local_hold(&a,frame(9,9,9,4)));
    CpuLocalAuthority b=owner();
    accept(&b,frame(1,1,1,1));
    CpuLocalEvent before={0},after={0};
    assert(cpu_local_enqueue(&b,CPU_LOCAL_POINTER,&before));
    assert(cpu_local_enqueue(&b,CPU_LOCAL_POINTER,&after));
    assert(cpu_local_dispatch(&b,after,frame(1,1,1,1)));
    assert(!cpu_local_dispatch(&b,before,frame(1,1,1,1)));
    CpuLocalGeometry nan=geom(2);nan.display_scale_bits=UINT64_C(0x7ff8000000000000);
    assert(!cpu_local_surface(&b,nan,true,true));
    assert(!cpu_local_enqueue(&b,CPU_LOCAL_KEY,&after));
    assert(!cpu_local_surface(&b,geom(2),true,true));
    assert(cpu_local_surface(&b,geom(3),true,true));
    accept(&b,frame(2,2,2,3));
    assert(!cpu_local_hold(&b,frame(3,2,3,3))); // same stamp, different observation
    accept(&b,frame(3,2,2,3)); // repaint same immutable observation/stamp
    b.issued=UINT64_MAX;
    assert(!cpu_local_enqueue(&b,CPU_LOCAL_KEY,&after));
    assert(!cpu_local_surface(&b,geom(4),true,true));
    puts("CPU_LOCAL_AUTHORITY_PASS");
}
