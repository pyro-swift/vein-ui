// Actual existing MacShell/NSWindow and WindowHost present_frame, no separate window/tree.
#import <Cocoa/Cocoa.h>
#import <QuartzCore/CATransaction.h>
#import <QuartzCore/CAMetalLayer.h>
#include "ui_abi.h"
#include <assert.h>
#include <libproc.h>
#include <sys/resource.h>
#include <time.h>

static void metric(unsigned tag){
    struct rusage r={0};struct rusage_info_v2 v={0};struct proc_taskinfo t={0};struct timespec ts;
    assert(clock_gettime(CLOCK_MONOTONIC,&ts)==0&&getrusage(RUSAGE_SELF,&r)==0);
    assert(proc_pid_rusage(getpid(),RUSAGE_INFO_V2,(rusage_info_t*)&v)==0);
    assert(proc_pidinfo(getpid(),PROC_PIDTASKINFO,0,&t,sizeof t)==sizeof t);
    uint64_t cpu=((uint64_t)r.ru_utime.tv_sec+r.ru_stime.tv_sec)*1000000+r.ru_utime.tv_usec+r.ru_stime.tv_usec;
    fprintf(stderr,"HOST_METRIC tag=%u ns=%llu cpu_us=%llu rss=%llu footprint=%llu\n",tag,
        (unsigned long long)ts.tv_sec*1000000000ull+ts.tv_nsec,(unsigned long long)cpu,
        (unsigned long long)t.pti_resident_size,(unsigned long long)v.ri_phys_footprint);
}
static void wait_ms(uint64_t h,unsigned ms){
    struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);
    uint64_t deadline=(uint64_t)t.tv_sec*1000000000ull+t.tv_nsec+ms*1000000ull;
    do{
        HostEvent e[32];uint64_t n=blood_ui_poll(h,50,e,32);
        (void)n;
        clock_gettime(CLOCK_MONOTONIC,&t);
    }while((uint64_t)t.tv_sec*1000000000ull+t.tv_nsec<deadline);
}
static uint64_t submit(uint64_t h,unsigned step,bool reject){
    QuadInst q[28]={0};
    q[0].rect=(blood_f32x4){10,30,100,50};q[0].fill=(blood_f16x4){0,0,1,1};
    q[1].rect=(blood_f32x4){10,30,100,50};q[1].fill=(blood_f16x4){.5,0,0,.5};
    q[2].rect=(blood_f32x4){120,30,120,50};q[2].radii=(blood_f16x4){8,8,8,8};
    q[2].fill=(blood_f16x4){0,.25,0,1};q[2].border=(blood_f16x4){2,0,0,0};q[2].second_ink=(blood_f16x4){1,1,1,1};
    if(reject)q[2].kind=2; // unsupported glass
    for(unsigned i=0;i<25;i++){
        q[i+3].rect=(blood_f32x4){10+(i%5)*170,150+(i/5)*24,165,20};
        q[i+3].fill=(blood_f16x4){.03,.05,.1,1};
    }
    char labels[4096]={0};size_t off=0;TextRun r[78]={0};
    for(unsigned i=0;i<78;i++){
        int n=snprintf(labels+off,sizeof labels-off,"Process %u %.1f",i,(double)((i+step)%100)/10);
        assert(n>0&&off+(size_t)n<sizeof labels);
        r[i]=(TextRun){.rect={10+(i%6)*145,290+(i/6)*22,140,20},.size_milli=208,.face=0,.rgba={255,255,255,255},.byte_off=(uint32_t)off,.byte_len=(uint32_t)n,.align=0x20};
        off+=(size_t)n;
    }
    r[0].rect=(blood_f32x4){10,90,240,23};r[0].face=1;
    StrokeInst st[59]={0};
    for(unsigned i=0;i<59;i++){
        float x=10+i*15,y=615+(i*7+step)%20;
        float ex=x+15,ey=615+((i+1)*7+step)%20;
        st[i]=(StrokeInst){.ctrl={x,y,0,0},.end_w={ex,ey,1,hypotf(ex-x,ey-y)},.arc={0,1,0,0},.ink={0,1,1,1},.meta={UINT32_MAX,255,1,0}};
    }
    return blood_ui_present_frame(h,q,28,NULL,0,NULL,0,r,78,(const uint8_t*)labels,off,st,59,NULL,0,NULL,0,2,0);
}

static CAMetalLayer *layer_in(NSView *v) {
    if([v.layer isKindOfClass:[CAMetalLayer class]])return (CAMetalLayer*)v.layer;
    for(NSView *sub in v.subviews){CAMetalLayer*l=layer_in(sub);if(l)return l;}
    return nil;
}
int main(int argc,char **argv){
    @autoreleasepool{
        assert(argc==2);bool trim=!strcmp(argv[1],"trim");
        const char *title="Vein hidden drawable diagnostic";
        uint64_t h=blood_ui_open(960,680,(const uint8_t*)title,strlen(title),UI_WINDOW_STANDARD|UI_WINDOW_START_HIDDEN|UI_WINDOW_NO_KEY);
        if(!h)return 10;
        NSWindow *win=(__bridge NSWindow*)blood_mac_nswindow(h);
        CAMetalLayer *layer=layer_in(win.contentView);assert(win&&layer);
        blood_ui_set_visible(h,1);wait_ms(h,500);assert(win.isVisible);
        CGSize size=layer.drawableSize;
        printf("PHASE backing=%.0fx%.0f drawables=%lu trim=%u\n",size.width,size.height,(unsigned long)layer.maximumDrawableCount,trim);
        assert(size.width>=960&&size.height>=680);
        for(unsigned i=0;i<4;i++){assert(submit(h,i,false)>0);wait_ms(h,1000);}
        metric(1);
        blood_ui_set_visible(h,0);assert(!win.isVisible);
        if(trim){
            [CATransaction begin];[CATransaction setDisableActions:YES];
            layer.drawableSize=CGSizeMake(1,1);
            [CATransaction commit];
        }
        wait_ms(h,2000);metric(2);
        assert(!win.isVisible);
        if(trim){
            assert(layer.drawableSize.width==1&&layer.drawableSize.height==1);
            [CATransaction begin];[CATransaction setDisableActions:YES];
            layer.drawableSize=size;
            [CATransaction commit];
        }
        blood_ui_set_visible(h,1);wait_ms(h,300);
        assert(win.isVisible&&CGSizeEqualToSize(layer.drawableSize,size));
        for(unsigned i=4;i<8;i++){assert(submit(h,i,false)>0);wait_ms(h,1000);}
        metric(3);assert(CGSizeEqualToSize(layer.drawableSize,size));
        blood_ui_close(h);puts("REST_DIAGNOSTIC_OK");
    }
}
