#import <AppKit/AppKit.h>
#include <stdint.h>
// Same-process AppKit queue only. No CGEvent, no cross-process lookup/input.
uint64_t fixture_cpu_click(float x,float y) {
    @autoreleasepool {
        NSWindow *w=nil;
        for(NSWindow *cand in NSApp.windows) {
            if([cand.title isEqualToString:@"Vein 25 CPU owned fixture"]) {
                if(w)return 0;
                w=cand;
            }
        }
        if(!w||!w.isVisible||!w.isKeyWindow||w.isMiniaturized)return 0;
        NSView *v=w.contentView;if(!v)return 0;
        NSPoint local=NSMakePoint(x,v.isFlipped?y:v.bounds.size.height-y);
        if(!NSPointInRect(local,v.bounds))return 0;
        NSPoint point=[v convertPoint:local toView:nil];
        for(unsigned i=0;i<2;i++){
           NSEvent *ev=[NSEvent mouseEventWithType:(i==0?NSEventTypeLeftMouseDown:NSEventTypeLeftMouseUp)
               location:point modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
               windowNumber:w.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
           if(!ev)return 0;
           [NSApp postEvent:ev atStart:NO];
        }
        return 1;
    }
}

extern uint64_t blood_mac_cpu_raster_status(uint64_t host,uint64_t*out,uint64_t cap);
extern uint64_t blood_mac_cpu_memory_status(uint64_t host,uint64_t*out,uint64_t cap);
uint64_t fixture_cpu_gauges(uint64_t h,uint64_t*out,uint64_t cap) {
 if(cap<15)return 0;
 return blood_mac_cpu_raster_status(h,out,9)==9 && blood_mac_cpu_memory_status(h,out+9,6)==6?15:0;
}

#include <stdbool.h>
uint64_t fixture_cpu_tick_count(bool advance){static uint64_t n=0;if(advance)n++;return n;}
