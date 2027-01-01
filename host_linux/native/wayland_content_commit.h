/* Internal, opt-in Wayland content owner. The caller owns display, surface,
 * role and globals, dispatches on the binding thread, and serializes all
 * wl_surface commits. No UI renderer or default shell selection lives here. */
#ifndef VEIN_WAYLAND_CONTENT_COMMIT_H
#define VEIN_WAYLAND_CONTENT_COMMIT_H
#include <wayland-client.h>
#include "presentation-time-client-protocol.h"
#include "wayland_content_admission.h"
#include "wayland_mapping_gauge.h"
#include <pthread.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <string.h>

typedef struct WcOwner WcOwner;
typedef struct {
    WcOwner *owner;
    Receipt r;
    struct wl_buffer *buffer;
    struct wl_callback *frame;
    struct wp_presentation_feedback *feedback;
    void *pixels;
    size_t size;
    uint64_t gauge_token;
    unsigned raw_presented,raw_discarded,output_events;
    uint32_t flags;
    int width,height,buffer_scale;
    bool prepared;
} WcSlot;
struct WcOwner {
    pthread_t thread;
    struct wl_display *display;
    struct wl_surface *surface;
    struct wl_shm *shm;
    struct wp_presentation *presentation;
    int32_t clock_id;
    FrameKey identity;
    uint64_t geometry_gen;
    uint64_t last_serial;
    int width,height,buffer_scale;
    WcSlot *active;
    WcMappingGauge *mapping_gauge;
    bool bound,poisoned,closing,transaction,proxies_destroyed,mapping_started,hidden;
    WcSlot slots[WC_SLOT_COUNT];
};
static inline bool wc_supported_clock(int32_t id) {
    return id==CLOCK_MONOTONIC||id==CLOCK_MONOTONIC_RAW;
}
static inline uint64_t wc_clock_ns(int32_t id) {
    struct timespec t;
    if(!wc_supported_clock(id)||clock_gettime(id,&t)||t.tv_sec<0||t.tv_nsec<0||t.tv_nsec>=1000000000||
       (uint64_t)t.tv_sec>(UINT64_MAX-(uint64_t)t.tv_nsec)/1000000000ull)return 0;
    return (uint64_t)t.tv_sec*1000000000ull+(uint64_t)t.tv_nsec;
}
static inline bool wc_on_thread(const WcOwner *o) {
    return o&&o->bound&&pthread_equal(o->thread,pthread_self());
}
static inline bool wc_bind(WcOwner *o,struct wl_display *display,struct wl_surface *surface,
                           struct wl_shm *shm,struct wp_presentation *presentation,
                           int32_t clock_id,FrameKey identity,bool xrgb_advertised,int w,int h,int buffer_scale) {
    if(!o||o->bound||!display||!surface||!shm||!xrgb_advertised||
       wl_proxy_get_version((struct wl_proxy*)surface)<4u||!wc_identity_valid(identity)||
       !wc_backing_admissible(w,h,buffer_scale))return false;
    *o=(WcOwner){.thread=pthread_self(),.display=display,.surface=surface,.shm=shm,
                 .presentation=presentation,.clock_id=clock_id,.identity=identity,
                 .geometry_gen=identity.geometry_gen,.width=w,.height=h,.buffer_scale=buffer_scale,.bound=true};
    for(unsigned i=0;i<WC_SLOT_COUNT;i++)o->slots[i].owner=o;
    return true;
}
/* Diagnostic opt-in before any backing or content submission. Caller keeps
 * the ledger alive on this thread through wc_after_disconnect. */
static inline bool wc_enable_mapping_gauge(WcOwner *o,WcMappingGauge *g) {
    if(!wc_on_thread(o)||o->hidden||!wc_content_admissible(true,o->closing,o->poisoned,o->transaction,o->active!=NULL)||
       o->last_serial||o->mapping_gauge||o->mapping_started)return false;
    for(unsigned i=0;i<WC_SLOT_COUNT;i++)
        if(o->slots[i].pixels||o->slots[i].buffer||o->slots[i].prepared)return false;
    if(!wc_mapping_gauge_open(g,o->identity))return false;
    o->mapping_gauge=g;
    return true;
}
/* Buffer ownership and presentation are independent. A compositor may keep
 * the current buffer until the next attachment. Two bounded slots allow
 * progress without rewriting a compositor-held buffer. */
static inline bool wc_reusable(const WcSlot *f) {
    return f&&wc_release_admissible(f->prepared,f->feedback!=NULL,f->frame!=NULL,
                                   f->buffer!=NULL,f->r.submitted,f->r.buffer_released);
}
static inline void wc_frame_done(void *d,struct wl_callback *cb,uint32_t time) {
    WcSlot *f=d;(void)time;
    if(!wc_on_thread(f->owner)||f->frame!=cb)return;
    receipt_frame_done(&f->r);f->frame=NULL;wl_callback_destroy(cb);
}
static const struct wl_callback_listener wc_frame_listener={.done=wc_frame_done};
static inline void wc_buffer_release(void *d,struct wl_buffer *b) {
    WcSlot *f=d;if(wc_on_thread(f->owner)&&f->buffer==b)receipt_buffer_release(&f->r);
}
static const struct wl_buffer_listener wc_buffer_listener={.release=wc_buffer_release};
static inline void wc_sync_output(void *d,struct wp_presentation_feedback *fb,struct wl_output *out) {
    WcSlot *f=d;(void)out;if(wc_on_thread(f->owner)&&f->feedback==fb)f->output_events++;
}
static inline void wc_presented(void *d,struct wp_presentation_feedback *fb,uint32_t hi,uint32_t lo,uint32_t nsec,
                         uint32_t refresh,uint32_t seqhi,uint32_t seqlo,uint32_t flags) {
    WcSlot *f=d;(void)refresh;(void)seqhi;(void)seqlo;
    WcOwner *o=f->owner;
    if(!wc_on_thread(o)||f->feedback!=fb)return;
    f->raw_presented++;f->flags=flags;
    uint64_t id=wl_proxy_get_id((struct wl_proxy*)fb);
    if(o->closing||o->poisoned||f->r.key.geometry_gen!=o->geometry_gen)receipt_invalidate(&f->r);
    receipt_presented(&f->r,f->r.key,id,o->clock_id,hi,lo,nsec,wc_clock_ns(o->clock_id));
    f->feedback=NULL;
    wp_presentation_feedback_destroy(fb);
}
static inline void wc_discarded(void *d,struct wp_presentation_feedback *fb) {
    WcSlot *f=d;
    if(!wc_on_thread(f->owner)||f->feedback!=fb)return;
    f->raw_discarded++;
    uint64_t id=wl_proxy_get_id((struct wl_proxy*)fb);
    receipt_discarded(&f->r,f->r.key,id);f->feedback=NULL;
    wp_presentation_feedback_destroy(fb);
}
static const struct wp_presentation_feedback_listener wc_feedback_listener={
    .sync_output=wc_sync_output,.presented=wc_presented,.discarded=wc_discarded
};
/* Caller harvests old receipt before reclaim. Reject any still-live native
 * buffer, callback or feedback, independently of logical receipt status. */
static inline bool wc_reclaim(WcOwner *o,WcSlot *f) {
    if(!wc_on_thread(o)||o->poisoned||o->closing||o->transaction||!f||f->owner!=o||
       (f!=&o->slots[0]&&f!=&o->slots[1])||o->active==f||!wc_reusable(f))return false;
    if(f->buffer)wl_buffer_destroy(f->buffer);
    if(f->pixels)(void)wc_unmap_owned(o->mapping_gauge,o->identity,(unsigned)(f-o->slots),f->pixels,f->size,f->gauge_token);
    *f=(WcSlot){.owner=o};
    return true;
}
/* Reserve a private mapping but do not attach or ask for feedback. Caller
 * renders/copies the already admitted XRGB scene into returned pixels and
 * must not retain any mutable pointer after submit. */
static inline uint32_t *wc_prepare(WcOwner *o,unsigned index,int w,int h,int buffer_scale,size_t *bytes) {
    if(bytes)*bytes=0;
    if(!wc_on_thread(o)||o->hidden||!wc_content_admissible(true,o->closing,o->poisoned,o->transaction,o->active!=NULL)||
       index>=WC_SLOT_COUNT||!bytes||
       !wc_backing_matches(w,h,buffer_scale,o->width,o->height,o->buffer_scale))return NULL;
    for(unsigned i=0;i<WC_SLOT_COUNT;i++)if(o->slots[i].prepared)return NULL;
    WcSlot *f=&o->slots[index];
    if(f->pixels||f->buffer)return NULL; /* explicit reclaim first */
    size_t stride=(size_t)w*4u, size=stride*(size_t)h;
    if(!size||size>WC_MAX_BYTES||size>INT32_MAX)return NULL;
    int fd=memfd_create("vein-wayland-content",MFD_CLOEXEC);
    if(fd<0)return NULL;
    if(ftruncate(fd,(off_t)size)){close(fd);return NULL;}
    uint64_t token=0;
    void *pixels=wc_map_owned(o->mapping_gauge,o->identity,index,fd,size,&token);
    if(pixels==MAP_FAILED){close(fd);return NULL;}
    o->mapping_started=true;
    struct wl_shm_pool *pool=wl_shm_create_pool(o->shm,fd,(int32_t)size);
    close(fd);
    if(!pool){(void)wc_unmap_owned(o->mapping_gauge,o->identity,index,pixels,size,token);return NULL;}
    struct wl_buffer *buffer=wl_shm_pool_create_buffer(pool,0,w,h,(int32_t)stride,WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    if(!buffer){(void)wc_unmap_owned(o->mapping_gauge,o->identity,index,pixels,size,token);return NULL;}
    if(wl_buffer_add_listener(buffer,&wc_buffer_listener,f)<0){wl_buffer_destroy(buffer);(void)wc_unmap_owned(o->mapping_gauge,o->identity,index,pixels,size,token);return NULL;}
    f->pixels=pixels;f->size=size;f->gauge_token=token;f->width=w;f->height=h;f->buffer_scale=buffer_scale;f->buffer=buffer;f->prepared=true;
    *bytes=size;return pixels;
}
/* Cancel a prepared but unattached mapping. No surface request has been
 * emitted at this point, so cancellation need not poison the role. */
static inline bool wc_cancel_prepared(WcOwner *o,unsigned index) {
    if(!wc_on_thread(o)||o->poisoned||o->closing||index>=WC_SLOT_COUNT||o->transaction||!o->slots[index].prepared)return false;
    WcSlot *f=&o->slots[index];f->prepared=false;
    return wc_reclaim(o,f);
}
/* Called on the surface owner thread only. All validation precedes surface
 * requests. Once a next-commit callback request is emitted, failures poison
 * this role: no subsequent content or state-only commit may consume it. */
static inline bool wc_submit(WcOwner *o,unsigned index,FrameKey key,bool feedback) {
    if(!wc_on_thread(o)||o->hidden||!wc_content_admissible(true,o->closing,o->poisoned,o->transaction,o->active!=NULL)||
       index>=WC_SLOT_COUNT||!wc_key_admissible(o->identity,o->geometry_gen,o->last_serial,key)||
       (feedback&&(!o->presentation||!wc_supported_clock(o->clock_id))))return false;
    WcSlot *f=&o->slots[index];
    if(!f->prepared||!f->buffer||!f->pixels||
       !wc_backing_matches(f->width,f->height,f->buffer_scale,o->width,o->height,o->buffer_scale))return false;
    // Seal the local mapping against accidental writes before any native request.
    if(mprotect(f->pixels,f->size,PROT_READ))return false;
    o->transaction=true;
    f->frame=wl_surface_frame(o->surface);
    if(!f->frame||wl_callback_add_listener(f->frame,&wc_frame_listener,f)<0)goto poison;
    uint64_t id=0;
    if(feedback){
        f->feedback=wp_presentation_feedback(o->presentation,o->surface);
        if(!f->feedback||wp_presentation_feedback_add_listener(f->feedback,&wc_feedback_listener,f)<0)goto poison;
        id=wl_proxy_get_id((struct wl_proxy*)f->feedback);
        if(!id)goto poison;
    }
    f->r=receipt_begin(key,id,o->clock_id,wc_supported_clock(o->clock_id)?o->clock_id:-2,wc_clock_ns(o->clock_id));
    if(feedback&&f->r.status!=PENDING)goto poison;
    /* No dispatch or arbitrary callback between request and exact content
     * commit; no role/min-size/scale-only commit may interleave. */
    wl_surface_set_buffer_scale(o->surface,f->buffer_scale);
    wl_surface_attach(o->surface,f->buffer,0,0);
    wl_surface_damage_buffer(o->surface,0,0,f->width,f->height);
    wl_surface_commit(o->surface);
    receipt_submitted(&f->r,wl_display_get_error(o->display)==0);
    f->prepared=false;o->transaction=false;o->active=f;o->last_serial=key.serial;
    if(!f->r.submitted){o->poisoned=true;return false;}
    return true;
poison:
    o->poisoned=true;o->transaction=false;
    return false;
}
/* State-only/empty commits are allowed only outside the atomic request
 * sequence and on a non-poisoned role. A pending receipt already belongs to
 * the earlier content commit; state operations never synthesize a receipt. */
static inline bool wc_state_commit_allowed(const WcOwner *o) {
    return wc_on_thread(o)&&wc_state_admissible(true,o->closing,o->poisoned,o->transaction);
}
/* On configure/scale/remap the caller advances generation before any state
 * commit. A prepared buffer for the old geometry must not be submitted. */
static inline bool wc_geometry_changed(WcOwner *o,uint64_t gen,int w,int h,int buffer_scale) {
    if(!wc_state_commit_allowed(o)||o->hidden||
       !wc_advance_geometry(&o->geometry_gen,gen,o->active?&o->active->r:NULL))return false;
    /* Suspend prepare/submit until a valid backing is installed. */
    o->width=o->height=o->buffer_scale=0;
    for(unsigned i=0;i<WC_SLOT_COUNT;i++)
        if(o->slots[i].prepared&&!wc_cancel_prepared(o,i))return false;
    if(!wc_backing_admissible(w,h,buffer_scale))return false;
    o->width=w;o->height=h;o->buffer_scale=buffer_scale;return true;
}
/* Detach on the binding thread. Revocation never authorizes reuse. Native
 * release, feedback and frame callbacks still belong to their original slot. */
static inline bool wc_hide(WcOwner *o,uint64_t gen) {
    if(!wc_state_commit_allowed(o)||o->hidden||
       !wc_advance_geometry(&o->geometry_gen,gen,o->active?&o->active->r:NULL))return false;
    o->hidden=true;
    o->width=o->height=o->buffer_scale=0;
    for(unsigned i=0;i<WC_SLOT_COUNT;i++)
        if(o->slots[i].prepared&&!wc_cancel_prepared(o,i))return false;
    wl_surface_attach(o->surface,NULL,0,0);
    wl_surface_commit(o->surface);
    if(wl_display_get_error(o->display)){o->poisoned=true;return false;}
    return true;
}

/* The caller owns role recreation and must acknowledge the new configure
 * before resume. Reject stale geometry without opening the content path. */
static inline bool wc_resume(WcOwner *o,uint64_t gen,int w,int h,int scale) {
    if(!wc_state_commit_allowed(o)||!o->hidden||o->active||
       !wc_backing_admissible(w,h,scale)||!wc_advance_geometry(&o->geometry_gen,gen,NULL))return false;
    o->width=w;o->height=h;o->buffer_scale=scale;o->hidden=false;
    return true;
}

/* At most one receipt outstanding. Timeout settles UNKNOWN, never display;
 * native buffer release is still independently required for reuse. */
static inline bool wc_finish(WcOwner *o,bool expired) {
    if(!wc_on_thread(o)||!o->active||o->transaction)return false;
    WcSlot *f=o->active;
    if(expired){
        receipt_timeout(&f->r);
        if(f->feedback){wp_presentation_feedback_destroy(f->feedback);f->feedback=NULL;}
        if(f->frame){wl_callback_destroy(f->frame);f->frame=NULL;}
    }
    if(f->r.status==PENDING||f->feedback||f->frame)return false;
    o->active=NULL;return true;
}
/* Caller destroys/unmaps role and surface after this fence; do not commit
 * again on this owner. Retain active feedback for real discard evidence. */
static inline bool wc_begin_close(WcOwner *o) {
    if(!wc_on_thread(o)||o->transaction)return false;
    o->closing=true;
    if(o->active)receipt_invalidate(&o->active->r);
    return true;
}
/* Drop only owner's proxies; caller then disconnects its owned display.
 * The mappings are never reused while the compositor may still own them. */
static inline bool wc_destroy_proxies(WcOwner *o) {
    if(!wc_on_thread(o)||!o->closing||o->transaction)return false;
    for(unsigned i=0;i<WC_SLOT_COUNT;i++){
        WcSlot *f=&o->slots[i];receipt_timeout(&f->r);
        if(f->feedback){wp_presentation_feedback_destroy(f->feedback);f->feedback=NULL;}
        if(f->frame){wl_callback_destroy(f->frame);f->frame=NULL;}
        if(f->buffer){wl_buffer_destroy(f->buffer);f->buffer=NULL;}
    }
    o->active=NULL;o->proxies_destroyed=true;return true;
}
/* Only after caller disconnects the owned display; no protocol calls. */
static inline void wc_after_disconnect(WcOwner *o) {
    if(!wc_on_thread(o)||!o->closing||!o->proxies_destroyed)return;
    for(unsigned i=0;i<WC_SLOT_COUNT;i++){
        WcSlot *f=&o->slots[i];
        if(f->pixels)(void)wc_unmap_owned(o->mapping_gauge,o->identity,i,f->pixels,f->size,f->gauge_token);
    }
    if(o->mapping_gauge)(void)wc_mapping_gauge_close(o->mapping_gauge,o->identity);
    *o=(WcOwner){0};
}
#endif
