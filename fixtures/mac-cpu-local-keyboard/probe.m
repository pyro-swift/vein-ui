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
static void post_arrow(NSWindow *win,unsigned short key,double ts){
    assert(win&&win.isKeyWindow&&win.isVisible&&!win.isMiniaturized);
    NSEvent *e=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0
        timestamp:ts windowNumber:win.windowNumber context:nil characters:@"" charactersIgnoringModifiers:@""
        isARepeat:NO keyCode:key];
    assert(e&&e.window==win);
    [NSApp postEvent:e atStart:NO]; // app-local queue only, never global event injection
}
static void post_fresh(NSWindow*win,unsigned short key){
    struct timespec t={.tv_nsec=2000000};nanosleep(&t,NULL);
    post_arrow(win,key,NSProcessInfo.processInfo.systemUptime);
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
        uint64_t h=blood_ui_open(960,680,(const uint8_t*)title,strlen(title),UI_WINDOW_STANDARD|UI_WINDOW_START_HIDDEN);
        assert(h);
        NSWindow*win=(__bridge NSWindow*)blood_mac_nswindow(h);assert(win);
        assert(blood_mac_cpu_local_enable(h,77)==1);
        assert(!blood_mac_cpu_local_enable(h,77));
        assert(!blood_ui_post_event(h,7,0,'X',0)); // raw injection remains blocked
        QuadInst q=quad(0,false);
        assert(blood_ui_present_frame(h,&q,1,NULL,0,NULL,0,NULL,0,NULL,0,NULL,0,NULL,0,NULL,0,2,0)>0);
        poll_owned(h,50);
        assert(win.isKeyWindow&&win.isVisible&&NSApp.isActive);
        CpuLocalFrame first={0},second={0},third={0},fourth={0},failed={0},fifth={0};
        assert(draw(h,1,1,0,false,&first)>0&&first.backing_serial>0&&first.serial>0);
        post_fresh(win,124);poll_owned(h,10);
        unsigned page=0;
        assert(blood_mac_cpu_local_take(h,&first)==2);page++;
        assert(!blood_mac_cpu_local_take(h,&first)); // consume once
        assert(draw(h,2,2,page,false,&second)>0&&second.backing_serial>first.backing_serial);
        uint64_t pixel=blood_mac_cpu_raster_pixel(h,40,80);
        assert(((pixel>>16)&255)>220); // page changed actual retained bitmap blue -> green
        post_fresh(win,123);poll_owned(h,10);
        assert(draw(h,3,3,page,false,&third)>0);
        assert(!blood_mac_cpu_local_take(h,&third)); // old native queued key revoked by refresh
        post_fresh(win,123); // app-local event not yet dequeued
        assert(draw(h,4,4,page,false,&fourth)>0);
        poll_owned(h,10);
        assert(!blood_mac_cpu_local_take(h,&fourth)); // timestamp before backing activation
        post_fresh(win,123);poll_owned(h,10);
        assert(!draw(h,5,5,page,true,&failed)&&failed.serial==0);
        assert(!blood_mac_cpu_local_take(h,&fourth)); // refusal revokes
        assert(draw(h,6,6,page,false,&fifth)>0);
        post_fresh(win,123);poll_owned(h,10);
        assert(blood_mac_cpu_local_take(h,&fifth)==1);page--;
        assert(!blood_mac_cpu_local_take(h,&fifth)&&page==0);
        CpuLocalFrame sixth={0};assert(draw(h,7,7,page,false,&sixth)>0);
        post_fresh(win,124);poll_owned(h,10);
        assert(blood_ui_set_visible(h,0)==1);
        assert(!blood_mac_cpu_local_take(h,&sixth));
        assert(blood_ui_close(h)==0);
        assert(!blood_mac_cpu_local_take(h,&sixth));
        puts("MAC_CPU_LOCAL_KEYBOARD_SYNTHETIC_OK");
    }
}
