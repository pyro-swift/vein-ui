#include "../../host_linux/native/wayland_content_admission.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    FrameKey owner={9,8,7,6,5,0,0};
    assert(wc_identity_valid(owner));
    FrameKey k=owner;k.revision=2;k.serial=3;
    assert(wc_key_admissible(owner,5,2,k));
    assert(!wc_key_admissible(owner,5,3,k));
    assert(!wc_key_admissible(owner,6,2,k));
    FrameKey wrong=k;wrong.host++;assert(!wc_key_admissible(owner,5,2,wrong));
    wrong=k;wrong.window++;assert(!wc_key_admissible(owner,5,2,wrong));
    wrong=k;wrong.device_gen++;assert(!wc_key_admissible(owner,5,2,wrong));
    wrong=k;wrong.layer_gen++;assert(!wc_key_admissible(owner,5,2,wrong));
    wrong=k;wrong.revision=0;assert(!wc_key_admissible(owner,5,2,wrong));
    assert(!wc_identity_valid(k));
    assert(wc_backing_matches(640,480,2,640,480,2));
    assert(!wc_backing_matches(640,480,1,640,480,2));
    assert(!wc_backing_matches(638,480,2,640,480,2));
    assert(!wc_backing_admissible(641,480,2));
    assert(!wc_backing_admissible(0,480,1));
    assert(!wc_backing_admissible(2049,480,1));
    assert(wc_state_admissible(true,false,false,false));
    assert(!wc_state_admissible(false,false,false,false));
    assert(!wc_state_admissible(true,true,false,false));
    assert(!wc_state_admissible(true,false,true,false));
    assert(!wc_state_admissible(true,false,false,true));
    assert(wc_content_admissible(true,false,false,false,false));
    assert(!wc_content_admissible(true,false,false,false,true));
    // The current displayed / discarded / expired backing is still held until
    // the exact native buffer release. A free other slot permits next content.
    for(unsigned m=0;m<64;m++){
        bool p=m&1,f=m&2,c=m&4,b=m&8,s=m&16,r=m&32;
        bool admitted=wc_release_admissible(p,f,c,b,s,r);
        if(p||f||c||(b&&s&&!r))assert(!admitted);
        else assert(admitted);
    }
    Receipt r=receipt_begin(k,17,4,4,10);receipt_submitted(&r,true);
    receipt_presented(&r,k,17,4,0,0,11,12);
    assert(r.status==DISPLAYED&&!r.buffer_released);
    assert(!wc_release_admissible(false,false,false,true,true,r.buffer_released));
    receipt_buffer_release(&r);
    assert(wc_release_admissible(false,false,false,true,true,r.buffer_released));
    receipt_invalidate(&r);
    assert(r.status==UNKNOWN&&r.presented_ns==0&&r.buffer_released);
    uint64_t generation=k.geometry_gen;
    Receipt pending=receipt_begin(k,18,4,4,10);
    receipt_submitted(&pending,true);
    FrameKey other=k;other.window++;
    Receipt sibling=receipt_begin(other,19,4,4,10);
    receipt_submitted(&sibling,true);
    assert(!wc_advance_geometry(&generation,4,&pending)&&!pending.invalidated);
    assert(wc_advance_geometry(&generation,6,&pending));
    assert(!wc_backing_matches(640,480,2,0,0,0));
    assert(!receipt_presented(&pending,k,18,4,0,0,11,12));
    assert(pending.status==UNKNOWN&&!pending.buffer_released);
    assert(receipt_presented(&sibling,other,19,4,0,0,11,12));
    assert(!wc_advance_geometry(&generation,6,NULL));
    assert(wc_advance_geometry(&generation,7,NULL));
    k.serial++;
    assert(!wc_key_admissible(owner,generation,3,k));
    k.geometry_gen=generation;
    assert(wc_key_admissible(owner,generation,3,k));
    Receipt fresh=receipt_begin(k,20,4,4,20);
    receipt_submitted(&fresh,true);
    assert(receipt_presented(&fresh,k,20,4,0,0,21,22));
    assert(wc_advance_geometry(&generation,8,&fresh));
    assert(fresh.status==UNKNOWN&&!fresh.presented_ns);
    puts("WAYLAND_CONTENT_ADMISSION_OK slot_cases=64 identity_and_state=1");
}
