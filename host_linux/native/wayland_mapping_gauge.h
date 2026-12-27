/* Opt-in numeric accounting of owned client-side mapping requests, not RSS,
 * compositor buffer residency, GPU allocation or presentation authority. */
#ifndef VEIN_WAYLAND_MAPPING_GAUGE_H
#define VEIN_WAYLAND_MAPPING_GAUGE_H
#include "wayland_content_admission.h"
#include <stddef.h>
#include <sys/mman.h>

typedef struct { uint64_t token, bytes; } WcMappingEntry;
typedef struct {
    FrameKey owner;
    bool bound, valid, closed;
    uint64_t acquired, released, mapped_bytes, peak_mapped_bytes;
    WcMappingEntry slots[WC_SLOT_COUNT];
} WcMappingGauge;

/* One externally retained ledger per owner lifetime, never reset on close. */
static inline bool wc_mapping_gauge_open(WcMappingGauge *g,FrameKey owner) {
    if(!g||g->bound||!wc_identity_valid(owner))return false;
    *g=(WcMappingGauge){.owner=owner,.bound=true,.valid=true};
    return true;
}
static inline bool wc_mapping_gauge_matches(const WcMappingGauge *g,FrameKey owner) {
    return g&&g->bound&&!g->closed&&key_equal(g->owner,owner);
}
static inline bool wc_mapping_gauge_acquire(WcMappingGauge *g,FrameKey owner,unsigned slot,size_t bytes,uint64_t *token) {
    if(token)*token=0;
    if(!wc_mapping_gauge_matches(g,owner)||!g->valid||slot>=WC_SLOT_COUNT||!token||!bytes||bytes>WC_MAX_BYTES||
       g->slots[slot].token||g->slots[slot].bytes||g->acquired==UINT64_MAX||
       g->mapped_bytes>(uint64_t)WC_SLOT_COUNT*WC_MAX_BYTES-bytes)return false;
    *token=++g->acquired;
    g->slots[slot]=(WcMappingEntry){.token=*token,.bytes=bytes};
    g->mapped_bytes+=bytes;
    if(g->mapped_bytes>g->peak_mapped_bytes)g->peak_mapped_bytes=g->mapped_bytes;
    return true;
}
static inline bool wc_mapping_gauge_release(WcMappingGauge *g,FrameKey owner,unsigned slot,uint64_t token,size_t bytes) {
    if(!wc_mapping_gauge_matches(g,owner)||!g->valid||slot>=WC_SLOT_COUNT||!token||!bytes||
       g->slots[slot].token!=token||g->slots[slot].bytes!=bytes||g->mapped_bytes<bytes||g->released>=g->acquired)return false;
    g->slots[slot]=(WcMappingEntry){0};g->mapped_bytes-=bytes;g->released++;
    return true;
}
static inline bool wc_mapping_gauge_balanced(const WcMappingGauge *g) {
    if(!g||!g->bound||!g->valid||!g->closed||g->mapped_bytes||g->acquired!=g->released)return false;
    for(unsigned i=0;i<WC_SLOT_COUNT;i++)if(g->slots[i].token||g->slots[i].bytes)return false;
    return true;
}
static inline bool wc_mapping_gauge_close(WcMappingGauge *g,FrameKey owner) {
    if(!wc_mapping_gauge_matches(g,owner))return false;
    g->closed=true;
    return wc_mapping_gauge_balanced(g);
}
static inline void wc_mapping_gauge_unavailable(WcMappingGauge *g,FrameKey owner) {
    if(wc_mapping_gauge_matches(g,owner))g->valid=false;
}
/* Shared actual mapping boundaries. Diagnostic overflow/failure is sticky
 * and does not change mapping admission or existing native ownership. The
 * caller must already own the mapping; tokens are diagnostic, not unmap authority. */
static inline void *wc_map_owned(WcMappingGauge *g,FrameKey owner,unsigned slot,int fd,size_t bytes,uint64_t *token) {
    if(token)*token=0;
    if(!token||!bytes||bytes>WC_MAX_BYTES)return MAP_FAILED;
    void *p=mmap(NULL,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,0);
    if(p!=MAP_FAILED&&g&&!wc_mapping_gauge_acquire(g,owner,slot,bytes,token))wc_mapping_gauge_unavailable(g,owner);
    return p;
}
static inline bool wc_unmap_owned(WcMappingGauge *g,FrameKey owner,unsigned slot,void *p,size_t bytes,uint64_t token) {
    bool ok=munmap(p,bytes)==0;
    if(g&&(!ok||!wc_mapping_gauge_release(g,owner,slot,token,bytes)))wc_mapping_gauge_unavailable(g,owner);
    return ok;
}
#endif
