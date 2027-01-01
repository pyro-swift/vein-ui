#define _GNU_SOURCE
#include <wayland-client.h>
#include "xdg-shell-client-protocol.h"
#include "presentation-time-client-protocol.h"
#include "../../host_linux/native/wayland_content_commit.h"
#ifdef VEIN125_CPU_PACKET
#include "cpu_packet.h"
#endif
#include "idle_reclaim.h"
#include "process_memory.h"
#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

typedef struct App App;
struct App {
    struct wl_display *display;
    struct wl_registry *registry;
    struct wl_compositor *compositor;
    struct wl_shm *shm;
    struct xdg_wm_base *wm;
    struct wl_surface *surface;
    struct xdg_surface *xdg;
    struct xdg_toplevel *top;
    struct wp_presentation *presentation;
    int32_t clock_id;
    bool configured,closed,format_ok;
    int width,height;
    uint64_t geometry_gen;
    WcOwner owner;
    WcMappingGauge mapping_gauge;
#ifdef VEIN125_CPU_PACKET
    VpScratchGauge scratch_gauge;
#endif
    bool cpu_packet_checked[WC_SLOT_COUNT];
    unsigned frames_drawn;
};
static uint64_t mono(void) {return wc_clock_ns(CLOCK_MONOTONIC);}
static const char *status(Status s) {
    switch(s) {case PENDING:return "PENDING";case UNKNOWN:return "UNKNOWN";case DROPPED:return "DROPPED";case DISPLAYED:return "DISPLAYED";}
    return "INVALID";
}
static void ping(void *data,struct xdg_wm_base *wm,uint32_t serial){(void)data;xdg_wm_base_pong(wm,serial);}
static const struct xdg_wm_base_listener wm_listener={.ping=ping};
static void shm_format(void *data,struct wl_shm *shm,uint32_t fmt) {
    App *a=data;(void)shm;if(fmt==WL_SHM_FORMAT_XRGB8888)a->format_ok=true;
}
static const struct wl_shm_listener shm_listener={.format=shm_format};
static void clock_evt(void *data,struct wp_presentation *p,uint32_t id) {
    App *a=data;(void)p;a->clock_id=(int32_t)id;
}
static const struct wp_presentation_listener presentation_listener={.clock_id=clock_evt};
static void global(void *data,struct wl_registry *reg,uint32_t name,const char *iface,uint32_t version) {
    App *a=data;
    if(!strcmp(iface,wl_compositor_interface.name)&&version>=4)
        a->compositor=wl_registry_bind(reg,name,&wl_compositor_interface,4);
    else if(!strcmp(iface,wl_shm_interface.name)) {
        a->shm=wl_registry_bind(reg,name,&wl_shm_interface,1);
        wl_shm_add_listener(a->shm,&shm_listener,a);
    } else if(!strcmp(iface,xdg_wm_base_interface.name)) {
        a->wm=wl_registry_bind(reg,name,&xdg_wm_base_interface,1);
        xdg_wm_base_add_listener(a->wm,&wm_listener,a);
    } else if(!strcmp(iface,wp_presentation_interface.name)) {
        a->presentation=wl_registry_bind(reg,name,&wp_presentation_interface,1);
        wp_presentation_add_listener(a->presentation,&presentation_listener,a);
    }
}
static void global_remove(void *d,struct wl_registry *r,uint32_t n){(void)d;(void)r;(void)n;}
static const struct wl_registry_listener registry_listener={.global=global,.global_remove=global_remove};
static void configured(void *d,struct xdg_surface *s,uint32_t serial) {
    App *a=d;xdg_surface_ack_configure(s,serial);a->configured=true;
}
static const struct xdg_surface_listener surface_listener={.configure=configured};
static void top_configure(void *d,struct xdg_toplevel *t,int32_t w,int32_t h,struct wl_array *states) {
    App *a=d;(void)t;(void)states;
    if(w>0&&h>0&&(a->width!=w||a->height!=h)) {
        if(w>2048||h>2048){a->closed=true;return;}
        a->width=w;a->height=h;a->geometry_gen++;
        if(a->owner.bound&&!a->owner.hidden&&!wc_geometry_changed(&a->owner,a->geometry_gen,w,h,1))a->closed=true;
    }
}
static void top_close(void *d,struct xdg_toplevel *t){App *a=d;(void)t;a->closed=true;}
static const struct xdg_toplevel_listener top_listener={.configure=top_configure,.close=top_close};

static bool pump(App *a,int timeout_ms) {
    if(wl_display_dispatch_pending(a->display)<0)return false;
    while(wl_display_prepare_read(a->display)!=0)if(wl_display_dispatch_pending(a->display)<0)return false;
    int fd=wl_display_get_fd(a->display);int flush=wl_display_flush(a->display);
    if(flush<0&&errno!=EAGAIN){wl_display_cancel_read(a->display);return false;}
    struct pollfd p={.fd=fd,.events=POLLIN|(flush<0?POLLOUT:0)};
    int n=poll(&p,1,timeout_ms);
    if(n>0&&(p.revents&POLLIN)) {
        if(wl_display_read_events(a->display)<0)return false;
        return wl_display_dispatch_pending(a->display)>=0;
    }
    wl_display_cancel_read(a->display);
    if(n<0&&errno!=EINTR)return false;
    return !(p.revents&(POLLERR|POLLHUP|POLLNVAL));
}
/* Same existing event pump, one absolute deadline per phase. This counts
 * pump calls (not kernel wakeups); no new periodic timer or thread. */
static bool idle_wait(App *a,uint64_t deadline,unsigned *calls) {
    while(!a->closed){
        uint64_t now=mono();if(!now)return false;if(now>=deadline)return true;
        (*calls)++;
        if(!pump(a,(int)((deadline-now+999999u)/1000000u)))return false;
    }
    return false;
}
static uint64_t process_cpu_ns(void) {
    struct timespec t;
    return clock_gettime(CLOCK_PROCESS_CPUTIME_ID,&t)==0?
        (uint64_t)t.tv_sec*1000000000ull+(uint64_t)t.tv_nsec:0;
}
static bool init_frame(App *a,unsigned i,uint32_t color,bool cpu_packet,bool gauge) {
#ifndef VEIN125_CPU_PACKET
    (void)gauge;
#endif
    int w=a->owner.width,h=a->owner.height;
    size_t bytes=0;
    uint32_t *pix=wc_prepare(&a->owner,i,w,h,a->owner.buffer_scale,&bytes);
    if(!pix)return false;
    if(cpu_packet){
#ifdef VEIN125_CPU_PACKET
        VpScratchGauge *scratch=gauge?&a->scratch_gauge:NULL;
        if(!vp_fixture_observed(pix,bytes,w,h,color==0x0000c080u,scratch,&a->owner)){
            (void)wc_cancel_prepared(&a->owner,i);return false;
        }
        // The scratch must have returned before any backing is submitted.
        // Both are measured independently at their actual ownership boundaries.
        if(scratch&&(!scratch->valid||scratch->owner!=&a->owner||scratch->bytes||
                    scratch->acquired!=a->frames_drawn+1u||scratch->released!=a->frames_drawn+1u||scratch->peak<bytes)){
            (void)wc_cancel_prepared(&a->owner,i);return false;
        }
        a->cpu_packet_checked[i]=true;
#else
        (void)wc_cancel_prepared(&a->owner,i);return false;
#endif
    }else for(size_t j=0;j<bytes/4;j++)pix[j]=color;
    a->frames_drawn++;
    return true;
}
static bool create_role(App *a) {
    a->configured=false;
    a->xdg=xdg_wm_base_get_xdg_surface(a->wm,a->surface);
    if(!a->xdg||xdg_surface_add_listener(a->xdg,&surface_listener,a)<0)return false;
    a->top=xdg_surface_get_toplevel(a->xdg);
    if(!a->top||xdg_toplevel_add_listener(a->top,&top_listener,a)<0)return false;
    xdg_toplevel_set_title(a->top,"Vein #125 owned presentation fixture");
    return true;
}
static void destroy_role(App *a) {
    if(a->top){xdg_toplevel_destroy(a->top);a->top=NULL;}
    if(a->xdg){xdg_surface_destroy(a->xdg);a->xdg=NULL;}
}
static void destroy_surface(App *a) {
    if(a->owner.bound)(void)wc_begin_close(&a->owner);
    destroy_role(a);
    if(a->surface){wl_surface_destroy(a->surface);a->surface=NULL;}
}
static void draw_record(const char *mode,const WcSlot *f,bool packet_checked) {
    printf("{\"mode\":\"%s\",\"serial\":%llu,\"surface\":%llu,\"geometry_gen\":%llu,"
           "\"feedback_id\":%llu,\"clock_id\":%d,\"submitted\":%s,\"status\":\"%s\","
           "\"commit_ns\":%llu,\"presented_ns\":%llu,\"raw_presented\":%u,\"raw_discarded\":%u,"
           "\"frame_called\":%s,\"buffer_released\":%s,\"invalidated\":%s,\"flags\":%u,"
           "\"width\":%d,\"height\":%d",
           mode,(unsigned long long)f->r.key.serial,(unsigned long long)f->r.key.window,
           (unsigned long long)f->r.key.geometry_gen,(unsigned long long)f->r.feedback_id,f->r.clock_id,
           f->r.submitted?"true":"false",status(f->r.status),(unsigned long long)f->r.commit_ns,
           (unsigned long long)f->r.presented_ns,f->raw_presented,f->raw_discarded,
           f->r.frame_called?"true":"false",f->r.buffer_released?"true":"false",
           f->r.invalidated?"true":"false",f->flags,f->width,f->height);
    if(packet_checked)fputs(",\"cpu_packet_checked\":true",stdout);
    puts("}");
}
/* Exercise the actual owner without creating a compositor connection. */
static int geometry_test(void) {
    WcOwner o = {.bound=true, .thread=pthread_self(), .geometry_gen=3,
                 .width=640, .height=480, .buffer_scale=2};
    FrameKey key = {1,2,3,4,3,5,6};
    o.active=&o.slots[0];
    o.active->owner=&o;
    o.active->r=receipt_begin(key,17,4,4,10);
    Receipt *r=&o.active->r;
    receipt_submitted(r,true);
    if(r->status!=PENDING || wc_geometry_changed(&o,3,0,0,0) || r->invalidated)return 1;
    if(wc_geometry_changed(&o,4,641,480,2) || o.geometry_gen!=4 ||
       o.width || o.height || o.buffer_scale || !r->invalidated)return 1;
    if(receipt_presented(r,key,17,4,0,0,11,12) || r->presented_ns ||
       r->buffer_released || o.active!=&o.slots[0])return 1;
    if(wc_geometry_changed(&o,4,640,480,2) || !wc_geometry_changed(&o,5,640,480,2) ||
       o.geometry_gen!=5 || !wc_backing_matches(640,480,2,o.width,o.height,o.buffer_scale))return 1;
    puts("WAYLAND_INVALID_BACKING_REVOKED");
    return 0;
}
#ifdef VEIN125_CPU_PACKET
// Keep one wl_surface and renew its xdg role. After unmap, an empty
// commit requests a new initial xdg configure before content can resume.
static bool hidden_cycles(App *a, const char *mode, unsigned *extra, uint64_t *scratch_peak) {
    WcOwner *o=&a->owner;
    for(unsigned cycle=0;cycle<3;cycle++){
        uint64_t old=o->geometry_gen, before=a->mapping_gauge.mapped_bytes;
        unsigned frames=a->frames_drawn, held=0;
        destroy_role(a);
        if(!wc_hide(o,++a->geometry_gen)||wc_hide(o,a->geometry_gen+1))return false;
        size_t bytes=0;
        if(wc_prepare(o,0,a->width,a->height,1,&bytes)||bytes)return false;
        for(unsigned i=0;i<WC_SLOT_COUNT;i++){
            WcSlot *f=&o->slots[i];
            if(f->buffer&&!f->r.buffer_released){
                ++held;
                if(wc_reclaim(o,f))return false;
            }
        }
        if(a->mapping_gauge.mapped_bytes!=before)return false;
        // A compositor may retain the last buffer until replacement.
        // Reap released slots only, and leave the busy mapping untouched.
        unsigned calls=0;
        if(!idle_wait(a,mono()+100000000ull,&calls)||a->frames_drawn!=frames)return false;
        unsigned free_slot=WC_SLOT_COUNT;
        for(unsigned i=0;i<WC_SLOT_COUNT;i++){
            WcSlot *f=&o->slots[i];
            if(f->buffer&&f->r.buffer_released){
                if(!wc_reusable(f)||f->r.status!=DISPLAYED)return false;
                draw_record(mode,f,true);
                if(!wc_reclaim(o,f))return false;
            }
            if(!f->pixels)free_slot=i;
        }
        if(free_slot==WC_SLOT_COUNT||!a->mapping_gauge.valid||a->closed)return false;
        uint64_t retained=a->mapping_gauge.mapped_bytes;
        process_memory("hidden");
        uint64_t start=mono();
        if(!create_role(a))return false;
        wl_surface_commit(a->surface);
        while(!a->configured&&!a->closed&&mono()-start<2000000000ull)if(!pump(a,20))return false;
        if(!a->configured||a->closed)return false;
        int scale=cycle==1?2:1;
        int w=a->width*scale,h=a->height*scale;
        if(wc_resume(o,old,w,h,scale)||wc_resume(o,a->geometry_gen+1,0,h,scale)||
           !wc_resume(o,++a->geometry_gen,w,h,scale))return false;
        FrameKey key=o->identity;
        key.serial=key.revision=frames+1;
        key.geometry_gen=old;
        if(!init_frame(a,free_slot,0x00204080u,true,true)||wc_submit(o,free_slot,key,true))return false;
        WcSlot *f=&o->slots[free_slot];
        if(f->size>*scratch_peak)*scratch_peak=f->size;
        key.geometry_gen=a->geometry_gen;
        if(!wc_submit(o,free_slot,key,true))return false;
        ++*extra;
        while(mono()-start<3000000000ull&&(f->r.status==PENDING||!f->r.frame_called))
            if(!pump(a,20))return false;
        if(!wc_finish(o,false)||f->r.status!=DISPLAYED||!key_equal(f->r.key,key))return false;
        uint64_t latency=mono()-start;
        process_memory("restore");
        fprintf(stderr,"HIDDEN_JSON {\"held\":%u,\"retained\":%llu,\"before\":%llu,\"restored\":%llu,\"scale\":%d,\"latency_ns\":%llu,\"pump_calls\":%u}\n",
                held,(unsigned long long)retained,(unsigned long long)before,(unsigned long long)a->mapping_gauge.mapped_bytes,
                scale,(unsigned long long)latency,calls);
    }
    return true;
}
#endif
int main(int argc,char **argv) {
    if(argc==2 && !strcmp(argv[1],"geometry-test"))return geometry_test();
    bool gauge=argc==3&&!strcmp(argv[2],"--mapping-gauge");
    if(argc!=2&&!gauge)return 2;
    const char *mode=argv[1];
    bool hidden=!strcmp(mode,"cpu-packet-hidden");
    bool cpu_packet=false;
    IdleTiming timing=idle_timing(mode);
    bool idle=timing.horizon_s!=0,trim=timing.trim;
#ifdef VEIN125_CPU_PACKET
    cpu_packet=!strcmp(mode,"cpu-packet")||idle||hidden;
#endif
    bool positive=!strcmp(mode,"presented")||cpu_packet,unknown=!strcmp(mode,"no-feedback"),kill=!strcmp(mode,"destroy");
    if((!positive&&!unknown&&!kill)||((idle||hidden)&&(!gauge||!cpu_packet)))return 2;
    App a={.clock_id=-1,.width=240,.height=180,.geometry_gen=1};
    int rc=1;unsigned count=0;
    uint64_t expected_mapped=0,before_disconnect=0;
    uint64_t idle_before=0,idle_after=0,idle_reclaimed=0,reclaimed_at_wake=0;
    unsigned restored=0,old_receipts=0,idle_pumps=0;
    uint64_t idle_start=0,threshold_elapsed=0,idle_elapsed=0,idle_cpu=0,wake_elapsed=0,end_idle_bytes=0,eligible_at_threshold=0;
    WcSlot saved[WC_SLOT_COUNT]={0};
#ifdef VEIN125_CPU_PACKET
    uint64_t expected_scratch_peak=0,scratch_before_disconnect=0,scratch_owner=0;
#endif
    a.display=wl_display_connect(NULL);
    if(!a.display)goto out;
    a.registry=wl_display_get_registry(a.display);
    wl_registry_add_listener(a.registry,&registry_listener,&a);
    if(wl_display_roundtrip(a.display)<0||wl_display_roundtrip(a.display)<0||
       !a.compositor||!a.wm||!a.shm||!a.format_ok)goto out;
    if((positive||kill)&&(!a.presentation||!wc_supported_clock(a.clock_id))) {rc=77;goto out;}
    a.surface=wl_compositor_create_surface(a.compositor);
    if(!create_role(&a))goto out;
    wl_surface_commit(a.surface);
    uint64_t deadline=mono()+3000000000ull;
    while(!a.configured&&!a.closed&&mono()<deadline)if(!pump(&a,50))goto out;
    if(!a.configured||a.closed)goto out;
    FrameKey identity={1,wl_proxy_get_id((struct wl_proxy*)a.surface),1,1,a.geometry_gen,0,0};
    if(!wc_bind(&a.owner,a.display,a.surface,a.shm,a.presentation,a.clock_id,identity,a.format_ok,a.width,a.height,1))goto out;
    if(gauge&&!wc_enable_mapping_gauge(&a.owner,&a.mapping_gauge))goto out;
#ifdef VEIN125_CPU_PACKET
    if(gauge&&cpu_packet){
        if(!vp_scratch_open(&a.scratch_gauge,&a.owner))goto out;
        scratch_owner=identity.window;
    }
#endif
    count=positive?2:1;
    for(unsigned i=0;i<count;i++) {
        WcSlot *f=&a.owner.slots[i];
        FrameKey k=identity;k.geometry_gen=a.geometry_gen;k.revision=k.serial=i+1;
        if(!init_frame(&a,i,i?0x0000c080u:0x00204080u,cpu_packet,gauge))goto out;
#ifdef VEIN125_CPU_PACKET
        if(gauge&&cpu_packet){
            if(f->size>expected_scratch_peak)expected_scratch_peak=f->size;
            if(a.scratch_gauge.peak!=expected_scratch_peak)goto out;
        }
#endif
        if(gauge){
            expected_mapped+=f->size;
            if(!a.mapping_gauge.valid||a.mapping_gauge.acquired!=i+1u||a.mapping_gauge.released||
               a.mapping_gauge.mapped_bytes!=expected_mapped)goto out;
        }
        FrameKey decoy=k;decoy.host++;
        if(wc_submit(&a.owner,i,decoy,!unknown)||!wc_state_commit_allowed(&a.owner)||
           !wc_submit(&a.owner,i,k,!unknown))goto out;
        size_t extra=0;
        if(wc_prepare(&a.owner,1u-i,a.width,a.height,1,&extra)||extra||
           wc_submit(&a.owner,i,k,!unknown)||wc_reclaim(&a.owner,f))goto out;
        if(kill) destroy_surface(&a);
        deadline=mono()+3000000000ull;
        while(mono()<deadline&&((f->r.status==PENDING)||(!kill&&!f->r.frame_called)))
            if(!pump(&a,20))goto out;
        if(!wc_finish(&a.owner,kill||mono()>=deadline))goto out;
        if(positive&&(f->r.status!=DISPLAYED||!f->raw_presented))goto out;
        if(unknown&&(f->r.status!=UNKNOWN||f->raw_presented||f->r.presented_ns))goto out;
        if(kill&&(f->r.status==DISPLAYED||!f->raw_discarded))goto out;
        if(positive&&i==0){
            // A real role-state commit, with no content request or receipt.
            if(!wc_state_commit_allowed(&a.owner))goto out;
            xdg_toplevel_set_min_size(a.top,1,1);
            wl_surface_commit(a.surface);
        }
    }
    if(idle){
        /* One deadline on the existing event pump. No draws, commits or new timer
         * while waiting. The compositor may legitimately retain current buffers. */
        process_memory("active");
        idle_start=mono();uint64_t cpu_start=process_cpu_ns();
        if(!idle_start||!cpu_start||
           !idle_wait(&a,idle_start+(uint64_t)timing.threshold_s*1000000000ull,&idle_pumps))goto out;
        threshold_elapsed=mono()-idle_start;
        idle_before=a.mapping_gauge.mapped_bytes;
        for(unsigned i=0;i<count;i++) saved[i]=a.owner.slots[i];
        old_receipts=count;
        unsigned reusable=WC_SLOT_COUNT;
        for(unsigned i=0;i<count;i++){
            WcOwner *o=&a.owner;WcSlot *f=&o->slots[i];
            if(!idle_reclaim_admissible(wc_on_thread(o),o->closing,o->poisoned,o->transaction,
                o->active!=NULL,f->owner==o,f->pixels!=NULL,f->buffer!=NULL,f->r.submitted,
                f->r.buffer_released,f->prepared,f->feedback!=NULL,f->frame!=NULL))continue;
            eligible_at_threshold+=f->size;
            if(reusable==WC_SLOT_COUNT)reusable=i;
            if(trim){
                uint64_t before=a.mapping_gauge.mapped_bytes, size=f->size, released=a.mapping_gauge.released;
                if(!wc_reclaim(o,f)||!a.mapping_gauge.valid||
                    a.mapping_gauge.mapped_bytes!=before-size||a.mapping_gauge.released!=released+1u)goto out;
                idle_reclaimed+=size;
            }
        }
        idle_after=a.mapping_gauge.mapped_bytes;
        process_memory("threshold");
        if(idle_before!=expected_mapped||idle_after+idle_reclaimed!=idle_before)goto out;
        if(!idle_wait(&a,idle_start+(uint64_t)timing.horizon_s*1000000000ull,&idle_pumps))goto out;
        process_memory("idle");
        uint64_t wake_start=mono(),cpu_end=process_cpu_ns();
        if(!wake_start||cpu_end<cpu_start)goto out;
        idle_elapsed=wake_start-idle_start;idle_cpu=cpu_end-cpu_start;
        end_idle_bytes=a.mapping_gauge.mapped_bytes;
        /* A release after the trim deadline is still a valid wake-time reuse,
         * never retroactive evidence of earlier reclaim. */
        for(unsigned i=0;i<count;i++){
            WcOwner *o=&a.owner;WcSlot *f=&o->slots[i];
            if(!f->pixels)continue;
            saved[i]=*f;
            if(reusable==WC_SLOT_COUNT&&idle_reclaim_admissible(wc_on_thread(o),o->closing,o->poisoned,o->transaction,
                o->active!=NULL,f->owner==o,true,f->buffer!=NULL,f->r.submitted,
                f->r.buffer_released,f->prepared,f->feedback!=NULL,f->frame!=NULL))reusable=i;
        }
        if(reusable<WC_SLOT_COUNT){
            WcSlot *f=&a.owner.slots[reusable];
            if(f->pixels){
                uint64_t before=a.mapping_gauge.mapped_bytes,size=f->size,released=a.mapping_gauge.released;
                if(!wc_reclaim(&a.owner,f)||!a.mapping_gauge.valid||
                    a.mapping_gauge.mapped_bytes!=before-size||a.mapping_gauge.released!=released+1u)goto out;
                reclaimed_at_wake=size;
            }
            FrameKey k=identity;k.geometry_gen=a.geometry_gen;k.revision=k.serial=3;
            if(!init_frame(&a,reusable,0x00204080u,cpu_packet,gauge))goto out;
#ifdef VEIN125_CPU_PACKET
            if(f->size>expected_scratch_peak)expected_scratch_peak=f->size;
#endif
            if(!f->gauge_token||f->gauge_token==saved[reusable].gauge_token||
                !wc_submit(&a.owner,reusable,k,true))goto out;
            deadline=mono()+3000000000ull;
            while(mono()<deadline&&(f->r.status==PENDING||!f->r.frame_called))
                if(!pump(&a,20))goto out;
            if(!wc_finish(&a.owner,mono()>=deadline)||f->r.status!=DISPLAYED||!f->raw_presented||
                !key_equal(f->r.key,k)||!a.mapping_gauge.valid)goto out;
            restored=1;wake_elapsed=mono()-wake_start;
        }
    }
#ifdef VEIN125_CPU_PACKET
    if(hidden&&!hidden_cycles(&a,mode,&restored,&expected_scratch_peak))goto out;
#endif
    if(idle)process_memory("wake");
    rc=0;
out:
    if(a.display) {
        destroy_surface(&a);
        uint64_t deadline=mono()+1000000000ull;
        while(mono()<deadline) {
            bool held=false;for(unsigned i=0;i<count;i++)if(a.owner.slots[i].buffer&&!a.owner.slots[i].r.buffer_released)held=true;
            if(!held||!pump(&a,20))break;
        }
        if(hidden){
            for(unsigned i=0;i<count;i++)if(a.owner.slots[i].buffer)draw_record(mode,&a.owner.slots[i],true);
        }
        else if(old_receipts){
            for(unsigned i=0;i<count;i++) draw_record(mode,&saved[i],true);
            if(restored)for(unsigned i=0;i<count;i++)if(a.owner.slots[i].r.key.serial==3)
                draw_record(mode,&a.owner.slots[i],true);
        }else for(unsigned i=0;i<count;i++) draw_record(mode,&a.owner.slots[i],a.cpu_packet_checked[i]);
        if(a.owner.bound)(void)wc_destroy_proxies(&a.owner);
        if(gauge){
            before_disconnect=a.mapping_gauge.mapped_bytes;
            if(!a.mapping_gauge.valid||(!idle&&!hidden&&(before_disconnect!=expected_mapped||a.mapping_gauge.released)))rc=1;
        }
#ifdef VEIN125_CPU_PACKET
        if(gauge&&cpu_packet)scratch_before_disconnect=a.scratch_gauge.bytes;
#endif
        if(a.presentation)wp_presentation_destroy(a.presentation);
        if(a.shm)wl_shm_destroy(a.shm);
        if(a.wm)xdg_wm_base_destroy(a.wm);
        if(a.compositor)wl_compositor_destroy(a.compositor);
        if(a.registry)wl_registry_destroy(a.registry);
        wl_display_disconnect(a.display);
    }
    if(a.owner.bound)wc_after_disconnect(&a.owner);
    if(idle||hidden)process_memory("close");
    if(gauge){
        const WcMappingGauge *g=&a.mapping_gauge;
        bool balanced=wc_mapping_gauge_balanced(g);
        if(!balanced||g->acquired!=count+restored||g->released!=count+restored||
            (!idle&&!hidden&&g->peak_mapped_bytes!=expected_mapped))rc=1;
        if(idle)fprintf(stderr,"IDLE_RECLAIM_JSON {\"trim\":%s,\"before_bytes\":%llu,\"after_bytes\":%llu,\"reclaimed_bytes\":%llu,\"reclaimed_at_wake_bytes\":%llu,\"restored\":%u,\"threshold_s\":%u,\"horizon_s\":%u,\"threshold_elapsed_ns\":%llu,\"idle_elapsed_ns\":%llu,\"idle_cpu_ns\":%llu,\"idle_pump_calls\":%u,\"wake_to_receipt_ns\":%llu,\"end_idle_bytes\":%llu,\"eligible_at_threshold_bytes\":%llu}\n",
            trim?"true":"false",(unsigned long long)idle_before,(unsigned long long)idle_after,
            (unsigned long long)idle_reclaimed,(unsigned long long)reclaimed_at_wake,restored,
            timing.threshold_s,timing.horizon_s,(unsigned long long)threshold_elapsed,
            (unsigned long long)idle_elapsed,(unsigned long long)idle_cpu,idle_pumps,
            (unsigned long long)wake_elapsed,(unsigned long long)end_idle_bytes,(unsigned long long)eligible_at_threshold);
        fprintf(stderr,"MAPPING_GAUGE_JSON {\"owner\":%llu,\"before_disconnect_bytes\":%llu,\"mapped_bytes\":%llu,"
                       "\"peak_mapped_bytes\":%llu,\"acquired\":%llu,\"released\":%llu,\"valid\":%s,\"closed\":%s,\"balanced\":%s}\n",
                (unsigned long long)g->owner.window,(unsigned long long)before_disconnect,(unsigned long long)g->mapped_bytes,
                (unsigned long long)g->peak_mapped_bytes,(unsigned long long)g->acquired,(unsigned long long)g->released,
                g->valid?"true":"false",g->closed?"true":"false",balanced?"true":"false");
    }
#ifdef VEIN125_CPU_PACKET
    if(gauge&&cpu_packet){
        const VpScratchGauge *s=&a.scratch_gauge;
        bool balanced=s->valid&&s->owner==&a.owner&&scratch_owner&&scratch_owner==a.mapping_gauge.owner.window&&
            !s->bytes&&s->acquired==count+restored&&s->released==count+restored;
        if(!balanced||scratch_before_disconnect||s->peak!=expected_scratch_peak)rc=1;
        fprintf(stderr,"CPU_SCRATCH_GAUGE_JSON {\"owner\":%llu,\"before_disconnect_bytes\":%llu,\"bytes\":%llu,"
                       "\"peak_bytes\":%llu,\"acquired\":%llu,\"released\":%llu,\"valid\":%s,\"balanced\":%s}\n",
                (unsigned long long)scratch_owner,(unsigned long long)scratch_before_disconnect,
                (unsigned long long)s->bytes,(unsigned long long)s->peak,
                (unsigned long long)s->acquired,(unsigned long long)s->released,
                s->valid?"true":"false",balanced?"true":"false");
    }
#endif
    if(rc)fprintf(stderr,"fixture %s exit %d clock=%d configured=%d\n",mode,rc,a.clock_id,a.configured);
    return rc;
}
