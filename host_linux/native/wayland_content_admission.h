/* Shared pure predicates used by the actual native content owner. */
#ifndef VEIN_WAYLAND_CONTENT_ADMISSION_H
#define VEIN_WAYLAND_CONTENT_ADMISSION_H
#include "wayland_content_receipt.h"
static inline bool wc_identity_valid(FrameKey k) {
    return k.host&&k.window&&k.device_gen&&k.layer_gen&&k.geometry_gen&&!k.revision&&!k.serial;
}
static inline bool wc_key_admissible(FrameKey owner,uint64_t geometry_gen,uint64_t last_serial,FrameKey candidate) {
    return key_valid(candidate)&&candidate.host==owner.host&&candidate.window==owner.window&&
           candidate.device_gen==owner.device_gen&&candidate.layer_gen==owner.layer_gen&&
           candidate.geometry_gen==geometry_gen&&candidate.serial>last_serial;
}
enum { WC_SLOT_COUNT=2, WC_MAX_DIM=2048, WC_MAX_BYTES=16*1024*1024 };
static inline bool wc_backing_admissible(int w,int h,int scale) {
    return w>0&&h>0&&w<=WC_MAX_DIM&&h<=WC_MAX_DIM&&scale>0&&w%scale==0&&h%scale==0;
}
/* A newer surface generation retires the old receipt even if no backing
 * can be allocated for the new dimensions. Recovery needs a fresh generation. */
static inline bool wc_advance_geometry(uint64_t *current,uint64_t next,Receipt *active) {
    if(next<=*current)return false;
    if(active)receipt_invalidate(active);
    *current=next;
    return true;
}
static inline bool wc_backing_matches(int w,int h,int scale,int expected_w,int expected_h,int expected_scale) {
    return wc_backing_admissible(w,h,scale)&&w==expected_w&&h==expected_h&&scale==expected_scale;
}
static inline bool wc_release_admissible(bool prepared,bool feedback,bool frame,bool buffer,bool submitted,bool released) {
    return !prepared&&!feedback&&!frame&&(!buffer||!submitted||released);
}
static inline bool wc_state_admissible(bool owner_thread,bool closing,bool poisoned,bool transaction) {
    return owner_thread&&!closing&&!poisoned&&!transaction;
}
static inline bool wc_content_admissible(bool owner_thread,bool closing,bool poisoned,bool transaction,bool active) {
    return wc_state_admissible(owner_thread,closing,poisoned,transaction)&&!active;
}
#endif
