/* Private CPU-local backing authority. No Displayed/scanout or OS action grant.
 * Single owning native UI thread, serialized with geometry and paint callbacks.
 * The host supplies its actual owner, surface and exact accepted packet identity;
 * neither public post_event nor an application-declared render mode may issue it. */
#ifndef VEIN_CPU_LOCAL_AUTHORITY_H
#define VEIN_CPU_LOCAL_AUTHORITY_H
#include <stdbool.h>
#include <stdint.h>

typedef struct { uint64_t window, rev; } CpuLocalStamp; /* ui.authority.Stamp */
typedef struct {
    uint64_t generation, logical_w, logical_h, pixel_w, pixel_h;
    uint64_t native_w_bits, native_h_bits, display_scale_bits, effective_scale_bits;
} CpuLocalGeometry;
typedef struct {
    uint64_t host;
    CpuLocalStamp stamp;
    CpuLocalGeometry geometry;
    uint64_t serial, backing_serial, observation;
} CpuLocalFrame;

typedef enum { CPU_LOCAL_OPEN_REFUSE, CPU_LOCAL_OPEN_STOCK, CPU_LOCAL_OPEN_FIXTURE } CpuLocalOpenMode;
static inline CpuLocalOpenMode cpu_local_open_mode(bool cpu_selected,bool hidden_standard,
                                                   bool no_key,uint64_t fixture_window) {
    if(!fixture_window)return CPU_LOCAL_OPEN_STOCK;
    return cpu_selected&&hidden_standard&&!no_key?CPU_LOCAL_OPEN_FIXTURE:CPU_LOCAL_OPEN_REFUSE;
}
typedef enum { CPU_LOCAL_UNSUPPORTED, CPU_LOCAL_POINTER, CPU_LOCAL_SCROLL, CPU_LOCAL_KEY } CpuLocalKind;
typedef struct { CpuLocalFrame frame; uint64_t sequence; CpuLocalKind kind; } CpuLocalEvent;
typedef struct {
    uint64_t host, window;
    CpuLocalGeometry geometry;
    CpuLocalFrame pending, active;
    uint64_t last_serial, last_backing_serial, last_rev, last_observation, issued, consumed;
    bool surface_valid, visible, focused, closing, has_pending, has_active;
} CpuLocalAuthority;

/* Exact finite positive binary64 native scale (memcpy from double), never
 * rounded to a milli-scale. Both display and effective scale affect authority. */
static inline bool cpu_local_scale_valid(uint64_t bits) {
    return bits>0 && bits<UINT64_C(0x7ff0000000000000);
}
static inline bool cpu_local_geometry_valid(CpuLocalGeometry g) {
    return g.generation && g.logical_w && g.logical_h && g.pixel_w && g.pixel_h &&
           cpu_local_scale_valid(g.native_w_bits)&&cpu_local_scale_valid(g.native_h_bits)&&
           cpu_local_scale_valid(g.display_scale_bits)&&cpu_local_scale_valid(g.effective_scale_bits);
}
static inline bool cpu_local_geometry_equal(CpuLocalGeometry a,CpuLocalGeometry b) {
    return a.generation==b.generation && a.logical_w==b.logical_w && a.logical_h==b.logical_h &&
           a.pixel_w==b.pixel_w && a.pixel_h==b.pixel_h &&
           a.native_w_bits==b.native_w_bits && a.native_h_bits==b.native_h_bits &&
           a.display_scale_bits==b.display_scale_bits && a.effective_scale_bits==b.effective_scale_bits;
}
static inline bool cpu_local_frame_equal(CpuLocalFrame a,CpuLocalFrame b) {
    return a.host==b.host && a.stamp.window==b.stamp.window && a.stamp.rev==b.stamp.rev &&
           cpu_local_geometry_equal(a.geometry,b.geometry) && a.serial==b.serial && a.backing_serial==b.backing_serial && a.observation==b.observation;
}
static inline CpuLocalAuthority cpu_local_open(uint64_t host,uint64_t window) {
    return (CpuLocalAuthority){.host=host,.window=window};
}
static inline void cpu_local_revoke(CpuLocalAuthority *a) {
    a->has_pending=false;a->has_active=false;
}
static inline void cpu_local_close(CpuLocalAuthority *a) {
    cpu_local_revoke(a);a->closing=true;
}
/* Native scale/size/visibility/focus changes are authority boundaries, even
 * without a frame. Invalid or conflicting geometry requires a newer epoch. */
static inline bool cpu_local_surface(CpuLocalAuthority *a,CpuLocalGeometry g,bool visible,bool focused) {
    if(a->closing||!a->host||!a->window)return false;
    if(!cpu_local_geometry_valid(g)||g.generation<a->geometry.generation||
       (g.generation==a->geometry.generation&&
        (!a->surface_valid||!cpu_local_geometry_equal(g,a->geometry)))) {
        cpu_local_revoke(a);
        if(g.generation>a->geometry.generation)a->geometry.generation=g.generation;
        a->surface_valid=false;return false;
    }
    if(!cpu_local_geometry_equal(g,a->geometry)||a->visible!=visible||a->focused!=focused)
        cpu_local_revoke(a);
    a->geometry=g;a->visible=visible;a->focused=focused;a->surface_valid=true;
    return true;
}
static inline bool cpu_local_ready(const CpuLocalAuthority *a) {
    return !a->closing&&a->surface_valid&&a->visible&&a->focused;
}
/* Call before actual submission. The host maps this serial to the exact
 * immutable packet, independently reserved expected native backing serial and Scene
 * stamp; a refused attempt consumes its own serial, not a successful backing. No
 * status-after-the-fact association. */
static inline bool cpu_local_hold(CpuLocalAuthority *a,CpuLocalFrame f) {
    if(f.host!=a->host||f.stamp.window!=a->window)return false;
    cpu_local_revoke(a);
    if(!cpu_local_ready(a)||!cpu_local_geometry_equal(f.geometry,a->geometry)||
       !f.stamp.rev||f.stamp.rev<a->last_rev||!f.observation||
       f.observation<a->last_observation||f.serial<=a->last_serial||
       f.backing_serial<=a->last_backing_serial||
       (f.stamp.rev==a->last_rev&&f.observation!=a->last_observation))return false;
    a->last_serial=f.serial;a->last_rev=f.stamp.rev;a->last_observation=f.observation;
    a->pending=f;a->has_pending=true;
    return true;
}
/* Native successful backing paint callback only. Refusal is terminal for that
 * serial; duplicate/foreign callbacks cannot replace a newer route. */
static inline bool cpu_local_paint(CpuLocalAuthority *a,CpuLocalFrame f,bool accepted) {
    if(!a->has_pending||!cpu_local_frame_equal(a->pending,f))return false;
    a->has_pending=false;
    if(!accepted||!cpu_local_ready(a)||!cpu_local_geometry_equal(f.geometry,a->geometry))return false;
    a->last_backing_serial=f.backing_serial;a->active=f;a->has_active=true;return true;
}
static inline bool cpu_local_kind_allowed(CpuLocalKind k) {
    return k==CPU_LOCAL_POINTER||k==CPU_LOCAL_SCROLL||k==CPU_LOCAL_KEY;
}
/* Stamp in the trusted native producer before enqueue (not at poll/dispatch).
 * This token accompanies the existing event payload, never replaces its
 * pointer/button/key values. Ordinary queue producers cannot obtain it. */
static inline bool cpu_local_enqueue(CpuLocalAuthority *a,CpuLocalKind k,CpuLocalEvent *out) {
    if(!out||!cpu_local_ready(a)||!a->has_active||!cpu_local_kind_allowed(k))return false;
    if(a->issued==UINT64_MAX){cpu_local_close(a);return false;}
    *out=(CpuLocalEvent){.frame=a->active,.sequence=++a->issued,.kind=k};return true;
}
/* Trusted Runner supplies its exact current route/model identity immediately
 * before hit/select. A popped event can be consumed at most once, even if
 * rejected. Rejected/stale input must never update the local reducer. */
static inline bool cpu_local_dispatch(CpuLocalAuthority *a,CpuLocalEvent e,CpuLocalFrame live) {
    if(e.frame.host!=a->host||e.frame.stamp.window!=a->window||!e.sequence||
       e.sequence<=a->consumed||e.sequence>a->issued)return false;
    a->consumed=e.sequence;
    return cpu_local_ready(a)&&a->has_active&&cpu_local_kind_allowed(e.kind)&&
       cpu_local_frame_equal(a->active,e.frame)&&cpu_local_frame_equal(a->active,live);
}
#endif
