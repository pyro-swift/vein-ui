// Included only by the optional staged native Mac CPU host, after MacShell.
// All functions operate on the borrowed owner on its AppKit main thread.
static bool shell_has_sibling_above_metal(const MacShell *s);
static uint64_t cpu_local_bits(double value) {
    uint64_t out=0; _Static_assert(sizeof out==sizeof value,"binary64");
    memcpy(&out,&value,sizeof out);return out;
}
static void cpu_local_host_clear_ticket(CpuLocalHost *l) {
    if(l->registered_event){CFRelease(l->registered_event);l->registered_event=NULL;}
}
static void cpu_local_host_revoke(MacShell *s) {
    if(!s||!s->cpu_local||![NSThread isMainThread])return;
    cpu_local_revoke(&s->cpu_local->authority);
    s->cpu_local->queued=false;
    cpu_local_host_clear_ticket(s->cpu_local);
}
static void cpu_local_host_close(MacShell *s) {
    if(!s||!s->cpu_local||![NSThread isMainThread])return;
    cpu_local_host_revoke(s);cpu_local_close(&s->cpu_local->authority);
}
static bool cpu_local_host_sync(MacShell *s) {
    if(!s||!s->cpu_local||![NSThread isMainThread])return false;
    CpuLocalHost *l=s->cpu_local;
    if(l->authority.closing||!s->cpu||s->metal||!s->window||!s->metal_view||
       shell_has_sibling_above_metal(s)||(s->overlay_metal_view&&!s->overlay_metal_view.isHidden)){
        cpu_local_host_revoke(s);return false;
    }
    NSSize bounds=s->metal_view.bounds.size;
    double display=s->window.backingScaleFactor,effective=s->scale*s->ui_scale;
    CpuLocalGeometry g={.generation=l->authority.geometry.generation,
        .logical_w=s->w_pt,.logical_h=s->h_pt,
        .native_w_bits=cpu_local_bits(bounds.width),.native_h_bits=cpu_local_bits(bounds.height),
        .display_scale_bits=cpu_local_bits(display),.effective_scale_bits=cpu_local_bits(effective)};
    if(g.logical_w&&g.logical_h&&isfinite(effective)&&effective>=1&&effective<=4&&
       display==(double)s->scale&&g.logical_w*effective<=4096&&g.logical_h*effective<=4096) {
        g.pixel_w=(uint64_t)llround(g.logical_w*effective);
        g.pixel_h=(uint64_t)llround(g.logical_h*effective);
    }
    if(!l->authority.surface_valid||!cpu_local_geometry_equal(g,l->authority.geometry)){
        cpu_local_host_revoke(s);
        if(g.generation==UINT64_MAX){cpu_local_close(&l->authority);return false;}
        g.generation++;
    }
    bool visible=s->window.isVisible&&!s->window.isMiniaturized&&
        (s->window.occlusionState&NSWindowOcclusionStateVisible)!=0;
    bool focused=s->window.isKeyWindow&&NSApp.isActive;
    if(l->authority.visible!=visible||l->authority.focused!=focused)cpu_local_host_revoke(s);
    return cpu_local_surface(&l->authority,g,visible,focused);
}
static bool cpu_local_host_backing(MacShell *s,CpuLocalFrame f) {
    UiCpuSurface*c=s->cpu;
    return c&&c->image&&c->last_result==UI_CPU_ACCEPTED&&c->accepted==f.backing_serial&&
        c->painted_frame==f.backing_serial&&c->painted_generation==c->generation&&
        c->generation==s->cpu_local->raster_generation&&
        c->pixel_w==f.geometry.pixel_w&&c->pixel_h==f.geometry.pixel_h&&
        c->logical_w==f.geometry.logical_w&&c->logical_h==f.geometry.logical_h&&
        cpu_local_bits(c->effective_scale)==f.geometry.effective_scale_bits;
}
static void cpu_local_host_painted(MacShell *s) {
    if(!s->cpu_local||![NSThread isMainThread])return;
    CpuLocalHost*l=s->cpu_local;
    if(!cpu_local_host_sync(s)||!l->authority.has_pending)return;
    CpuLocalFrame f=l->authority.pending;
    bool accepted=cpu_local_host_backing(s,f)&&s->cpu->generation==l->raster_generation;
    if(cpu_local_paint(&l->authority,f,accepted)){
        // NSEvent.timestamp and systemUptime are seconds since system startup.
        // Strict inequality rejects a key already in AppKit's queue at paint time.
        l->paint_uptime=NSProcessInfo.processInfo.systemUptime;
        if(!isfinite(l->paint_uptime)||l->paint_uptime<=0)cpu_local_host_revoke(s);
    }
}
static bool cpu_local_host_key(MacShell *s,NSEvent *e) {
    if(!s||!s->cpu_local||![NSThread isMainThread]||e.type!=NSEventTypeKeyDown)return false;
    // Diagnostic only: registered synthetic arrow keys, no repeat/text/IME/chords.
    uint64_t action=e.keyCode==123?1:e.keyCode==124?2:0;
    NSEventModifierFlags prohibited=NSEventModifierFlagCommand|NSEventModifierFlagControl|
        NSEventModifierFlagOption|NSEventModifierFlagShift;
    if(!action||(e.modifierFlags&prohibited)||e.isARepeat)return false;
    CpuLocalHost*l=s->cpu_local;
    double now=NSProcessInfo.processInfo.systemUptime;
    if(e.window!=s->window||!cpu_local_host_sync(s)||!l->authority.has_active)return true;
    if(!cpu_local_host_backing(s,l->authority.active)){cpu_local_host_revoke(s);return true;}
    // AppKit may copy a posted event. No identity fallback: such a run fails closed.
    if(l->registered_event!=(__bridge CFTypeRef)e)return true;
    cpu_local_host_clear_ticket(l); // exact object is consumed even if a later predicate refuses
    if(l->queued||!isfinite(e.timestamp)||
       !isfinite(now)||e.timestamp<=l->paint_uptime||e.timestamp>now)return true;
    if(cpu_local_enqueue(&l->authority,CPU_LOCAL_KEY,&l->event)){
        l->action=action;l->queued=true;
    }
    return true; // never forward this diagnostic key to the ordinary raw route
}
