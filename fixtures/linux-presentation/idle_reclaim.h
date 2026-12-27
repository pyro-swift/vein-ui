/* Fixture-only admission. Logical receipt status never proves native release. */
#ifndef VEIN_IDLE_RECLAIM_H
#define VEIN_IDLE_RECLAIM_H
#include "../../host_linux/native/wayland_content_admission.h"
static inline bool idle_reclaim_admissible(bool owner_thread,bool closing,bool poisoned,
    bool transaction,bool active,bool exact_slot,bool pixels,bool buffer,bool submitted,
    bool released,bool prepared,bool feedback,bool frame) {
    return wc_content_admissible(owner_thread,closing,poisoned,transaction,active)&&
        exact_slot&&pixels&&buffer&&submitted&&released&&
        wc_release_admissible(prepared,feedback,frame,buffer,submitted,released);
}
#endif
