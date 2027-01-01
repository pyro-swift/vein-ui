// One private synthetic app-owned window; no CGEvent, real process data or external input.
#import <Cocoa/Cocoa.h>
#include "cpu_local_host.h"
#include <assert.h>
#include <time.h>

static void poll_owned(uint64_t h,unsigned loops) {
    for(unsigned i=0;i<loops;i++){
        HostEvent events[32];uint64_t n=blood_ui_poll(h,10,events,32);
        for(uint64_t j=0;j<n;j++)assert(events[j].kind==1||events[j].kind==2||
            events[j].kind==10u||events[j].kind==UI_EV_BLUR||events[j].kind==UI_EV_FOCUS);
    }
}
static uint64_t wait_visible(uint64_t h) {
    struct timespec t;assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);
    uint64_t deadline=(uint64_t)t.tv_sec*1000000000u+(uint64_t)t.tv_nsec+2000000000u;
    uint64_t flags;
    do {
        poll_owned(h,1);
        flags=blood_mac_cpu_local_visibility(h);
        if(flags==CPU_LOCAL_VIS_READY)break;
        assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);
    }while((uint64_t)t.tv_sec*1000000000u+(uint64_t)t.tv_nsec<deadline);
    return flags;
}
static NSEvent* post_arrow(uint64_t h,NSWindow *win,unsigned short key,double ts,bool register_event){
    assert(win&&win.isKeyWindow&&win.isVisible&&!win.isMiniaturized);
    NSEvent *e=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0
        timestamp:ts windowNumber:win.windowNumber context:nil characters:@"" charactersIgnoringModifiers:@""
        isARepeat:NO keyCode:key];
    assert(e&&e.window==win);
    if(register_event)assert(blood_mac_cpu_local_register_key(h,(__bridge const void*)e)==1);
    [NSApp postEvent:e atStart:NO]; // app-local queue only, never global event injection
    return e;
}
static NSEvent* post_fresh(uint64_t h,NSWindow*win,unsigned short key,bool register_event){
    struct timespec t={.tv_nsec=2000000};nanosleep(&t,NULL);
    return post_arrow(h,win,key,NSProcessInfo.processInfo.systemUptime,register_event);
}
static QuadInst quad(unsigned page,bool refuse){
    QuadInst q={0};q.rect=(blood_f32x4){10,30,100,50};
    q.fill=page?(blood_f16x4){0,1,0,1}:(blood_f16x4){0,0,1,1};
    if(refuse)q.kind=2;
    return q;
}
static uint64_t draw(uint64_t h,uint64_t rev,uint64_t observation,unsigned page,bool refuse,CpuLocalFrame*key){
    QuadInst q=quad(page,refuse);
    return blood_mac_cpu_local_present(h,(CpuLocalStamp){.window=77,.rev=rev},observation,&q,1,NULL,0,NULL,0,key);
}
int main(void){
    @autoreleasepool {
        assert(setenv("BLOOD_UI_MAC_CPU_RASTER","1",1)==0);
        const char*title="Vein private CPU local keyboard fixture";
        assert(!blood_mac_cpu_local_open(960,680,(const uint8_t*)title,strlen(title),0));
        // Stock CPU negative: one hidden shell, never reveal or interact; close before the fixture.
        uint64_t stock=blood_ui_open(960,680,(const uint8_t*)title,strlen(title),UI_WINDOW_STANDARD|UI_WINDOW_START_HIDDEN);
        assert(stock);
        CpuLocalFrame stock_key={0};
        assert(!draw(stock,1,1,0,false,&stock_key)&&!stock_key.serial);
        assert(!blood_mac_cpu_local_take(stock,&stock_key));
        assert(blood_ui_close(stock)==0);
        assert(!blood_mac_cpu_local_take(stock,&stock_key));
        uint64_t h=blood_mac_cpu_local_open(960,680,(const uint8_t*)title,strlen(title),77);
        assert(h&&h!=stock);
        NSWindow*win=(__bridge NSWindow*)blood_mac_nswindow(h);assert(win);
        assert(!blood_ui_post_event(h,7,0,'X',0)); // raw injection remains blocked
        assert(!(blood_mac_cpu_local_visibility(h)&(CPU_LOCAL_VIS_REQUESTED|CPU_LOCAL_VIS_VISIBLE)));
        // Pre-image reveal request returns false but records show_requested.
        assert(!blood_ui_set_visible(h,1));
        assert((blood_mac_cpu_local_visibility(h)&(CPU_LOCAL_VIS_REQUESTED|CPU_LOCAL_VIS_VISIBLE))==CPU_LOCAL_VIS_REQUESTED);
        QuadInst q=quad(0,false);
        assert(blood_ui_present_frame(h,&q,1,NULL,0,NULL,0,NULL,0,NULL,0,NULL,0,NULL,0,NULL,0,2,0)>0);
        uint64_t visibility=wait_visible(h);
        fprintf(stderr,"CPU_LOCAL_VISIBILITY flags=%llu expected=%u\n",
            (unsigned long long)visibility,CPU_LOCAL_VIS_READY);
        if(visibility!=CPU_LOCAL_VIS_READY){
            assert(blood_ui_close(h)==0&&!blood_mac_cpu_local_visibility(h));
            return 42; // bounded, explicit native visibility blocker, no input attempted
        }
        CpuLocalFrame first={0},second={0},third={0},fourth={0},failed={0},fifth={0};
        assert(draw(h,1,1,0,false,&first)>0&&first.backing_serial>0&&first.serial>0);
        post_fresh(h,win,124,false);poll_owned(h,10);
        assert(!blood_mac_cpu_local_take(h,&first)); // exact own window, unregistered event is refused
        NSEvent*registered=post_fresh(h,win,124,true);
        [NSApp postEvent:registered atStart:NO]; // duplicate exact object, at most one route
        poll_owned(h,10);
        unsigned page=0;
        assert(blood_mac_cpu_local_take(h,&first)==2);page++;
        assert(!blood_mac_cpu_local_take(h,&first)); // consume once
        assert(!blood_mac_cpu_local_register_key(h,(__bridge const void*)registered)); // no replay registration
        assert(draw(h,2,2,page,false,&second)>0&&second.backing_serial>first.backing_serial);
        uint64_t pixel=blood_mac_cpu_raster_pixel(h,40,80);
        assert(((pixel>>16)&255)>220); // page changed actual retained bitmap blue -> green
        post_fresh(h,win,123,true);poll_owned(h,10);
        assert(draw(h,3,3,page,false,&third)>0);
        assert(!blood_mac_cpu_local_take(h,&third)); // old native queued key revoked by refresh
        post_fresh(h,win,123,true); // app-local event not yet dequeued
        assert(draw(h,4,4,page,false,&fourth)>0);
        poll_owned(h,10);
        assert(!blood_mac_cpu_local_take(h,&fourth)); // registration revoked before dequeue; timestamp fence also rejects
        post_fresh(h,win,123,true);poll_owned(h,10);
        assert(!draw(h,5,5,page,true,&failed)&&failed.serial==0);
        assert(!blood_mac_cpu_local_take(h,&fourth)); // refusal revokes
        assert(draw(h,6,6,page,false,&fifth)>0);
        post_fresh(h,win,123,true);poll_owned(h,10);
        assert(blood_mac_cpu_local_take(h,&fifth)==1);page--;
        assert(!blood_mac_cpu_local_take(h,&fifth)&&page==0);
        CpuLocalFrame sixth={0};assert(draw(h,7,7,page,false,&sixth)>0);
        post_fresh(h,win,124,true);poll_owned(h,10);
        assert(blood_ui_set_visible(h,0)==1);
        assert(!blood_mac_cpu_local_take(h,&sixth));
        assert(blood_ui_close(h)==0);
        assert(!blood_mac_cpu_local_take(h,&sixth));
        puts("MAC_CPU_LOCAL_KEYBOARD_SYNTHETIC_OK");
    }
}
