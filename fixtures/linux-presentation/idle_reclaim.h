/* Fixture-only admission. Logical receipt status never proves native release. */
#ifndef VEIN_IDLE_RECLAIM_H
#define VEIN_IDLE_RECLAIM_H
#include "../../host_linux/native/wayland_content_admission.h"
#include <string.h>
typedef struct {unsigned threshold_s,horizon_s;bool trim;} IdleTiming;
static inline IdleTiming idle_timing(const char *mode) {
    if(!strcmp(mode,"cpu-packet-idle-control"))return (IdleTiming){2,2,false};
    if(!strcmp(mode,"cpu-packet-idle-reclaim"))return (IdleTiming){2,2,true};
    if(!strcmp(mode,"cpu-packet-idle-control-long"))return (IdleTiming){10,10,false};
    if(!strcmp(mode,"cpu-packet-idle-reclaim-2s-long"))return (IdleTiming){2,10,true};
    if(!strcmp(mode,"cpu-packet-idle-reclaim-10s-long"))return (IdleTiming){10,10,true};
    return (IdleTiming){0};
}
static inline bool idle_reclaim_admissible(bool owner_thread,bool closing,bool poisoned,
    bool transaction,bool active,bool exact_slot,bool pixels,bool buffer,bool submitted,
    bool released,bool prepared,bool feedback,bool frame) {
    return wc_content_admissible(owner_thread,closing,poisoned,transaction,active)&&
        exact_slot&&pixels&&buffer&&submitted&&released&&
        wc_release_admissible(prepared,feedback,frame,buffer,submitted,released);
}
#endif
