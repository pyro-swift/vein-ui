#import <Cocoa/Cocoa.h>
#include "ui_abi.h"
#include "native_cpu_raster.h"
#include <assert.h>
#include <libproc.h>
#include <sys/resource.h>
#include <time.h>

DamageTrial trial;
enum { CELLS=48, N=30 };
typedef struct { TextRun runs[CELLS]; uint8_t text[CELLS][4]; } Grid;
static Grid grid(unsigned tick, unsigned changed) {
    Grid g={0};
    for(unsigned i=0;i<CELLS;i++){
        g.runs[i]=(TextRun){.rect={24+220*(i%4),36+48*(i/4),180,32},
            .byte_off=4*i,.byte_len=4,.size_milli=240,.rgba={240,240,240,255}};
        unsigned value=1000+i+(i<changed?tick:0);
        char buf[8];
        assert(snprintf(buf,sizeof buf,"%04u",value)==4);
        memcpy(g.text[i],buf,4);
    }
    return g;
}

// Stable indices are the known cell identities. Only plain, clipped,
// fixed-font text is in scope. Geometry, ordering or font changes fall back.
static CGRect damage(const Grid *old,const Grid *next,double scale) {
    CGRect box=CGRectNull;
    for(unsigned i=0;i<CELLS;i++){
        TextRun a=old->runs[i], b=next->runs[i];
        if(a.byte_len==b.byte_len&&!memcmp(&a,&b,sizeof a)&&
           !memcmp(old->text[i],next->text[i],4))continue;
        a.byte_len=b.byte_len=0;
        if(memcmp(&a,&b,sizeof a))return CGRectNull;
        if(old->runs[i].byte_len)box=CGRectUnion(box,cell_bounds(&old->runs[i]));
        if(next->runs[i].byte_len)box=CGRectUnion(box,cell_bounds(&next->runs[i]));
    }
    return CGRectIsNull(box)?CGRectNull:CGRectInset(box,-2/scale,-2/scale);
}

static void paint(UiCpuSurface *s,const Grid *g,unsigned w,double scale) {
    assert(ui_cpu_render(s,w,680,scale,NULL,0,g->runs,CELLS,&g->text[0][0],
        sizeof g->text,NULL,0,NULL,0,0,0,0)==UI_CPU_ACCEPTED);
}
static void parity(double scale) {
    UiCpuSurface ref={0},test={0};
    Grid old=grid(0,0);
    old.runs[1].rect=(blood_f32x4){28,36,170,32};
    old.runs[0].clip=(blood_f32x4){25,36,32,28};
    unsigned w=960;
    for(int j=0;j<7;j++){
        Grid next=old;
        if(j==1)next.text[0][1]='9';
        if(j==2)next.runs[0].byte_len=0;
        if(j==3)next.runs[0].byte_len=4;
        if(j==4)next.runs[1].rect[0]+=123;
        if(j==5){w=968;next.text[2][2]='5';}
        if(j==6)next.runs[1].size_milli+=32;
        trial.bounds=CGRectNull;
        paint(&ref,&next,w,scale);
        trial.bounds=damage(&old,&next,scale);
        uint64_t count=trial.partial;
        paint(&test,&next,w,scale);
        assert(trial.partial-count==(j>=1&&j<=3));
        assert(!memcmp(CGBitmapContextGetData(ref.retained),CGBitmapContextGetData(test.retained),
                       ref.pixel_w*ref.pixel_h*4));
        old=next;
    }
    // Compare every sparse and dense benchmark transition away from the timer.
    for(unsigned changed=1;changed<=CELLS;changed+=CELLS-1){
        old=grid(0,0);
        trial.bounds=CGRectNull;
        paint(&test,&old,960,scale);
        for(unsigned tick=1;tick<=N;tick++){
            Grid next=grid(tick,changed);
            trial.bounds=CGRectNull;
            paint(&ref,&next,960,scale);
            trial.bounds=damage(&old,&next,scale);
            uint64_t before=trial.partial;
            paint(&test,&next,960,scale);
            assert(trial.partial==before+1);
            assert(!memcmp(CGBitmapContextGetData(ref.retained),CGBitmapContextGetData(test.retained),
                           ref.pixel_w*ref.pixel_h*4));
            old=next;
        }
    }
    ui_cpu_retire(&ref);ui_cpu_retire(&test);
    ui_ct_destroy(&ref.text);ui_ct_destroy(&test.text);
    printf("parity scale=%.2f frames=67 partial=63 identical=67\n",scale);
}

static uint64_t now(void){return clock_gettime_nsec_np(CLOCK_MONOTONIC);}
static void wait_until(uint64_t h,uint64_t deadline) {
    do {
        HostEvent events[32];
        (void)blood_ui_poll(h,0,events,32);
        if(now()>=deadline)return;
        usleep(500);
    }while(now()<deadline);
}
static void submit(uint64_t h,const Grid *g) {
    assert(blood_ui_present_frame(h,NULL,0,NULL,0,NULL,0,g->runs,CELLS,
        &g->text[0][0],sizeof g->text,NULL,0,NULL,0,NULL,0,2,0)>0);
}
static struct rusage_info_v2 usage(void){
    struct rusage_info_v2 u={0};
    assert(proc_pid_rusage(getpid(),RUSAGE_INFO_V2,(rusage_info_t*)&u)==0);
    return u;
}
static int by_time(const void *a,const void *b){
    uint64_t x=*(const uint64_t*)a,y=*(const uint64_t*)b;
    return (x>y)-(x<y);
}
static void measure(uint64_t h,unsigned changes,bool clip) {
    Grid old=grid(0,0);
    trial.bounds=CGRectNull;
    submit(h,&old);
    wait_until(h,now()+100000000);
    uint64_t a[9],b[9],m[6],n[6],times[N]={0},total=0;
    assert(blood_mac_cpu_raster_status(h,a,9)==9&&blood_mac_cpu_memory_status(h,m,6)==6);
    trial=(DamageTrial){.bounds=CGRectNull};
    struct rusage_info_v2 start=usage();
    uint64_t t=now();
    for(unsigned i=0;i<N;i++){
        @autoreleasepool {
            Grid next=grid(i+1,changes);
            uint64_t begin=now();
            // Static frames have already been suppressed by #211.
            if(changes){
                trial.bounds=clip?damage(&old,&next,a[5]/960.0):CGRectNull;
                submit(h,&next);
            }
            times[i]=now()-begin;
            total+=times[i];
            old=next;
            wait_until(h,t+(i+1)*40000000ull);
        }
    }
    uint64_t elapsed=now()-t;
    struct rusage_info_v2 end=usage();
    assert(blood_mac_cpu_raster_status(h,b,9)==9&&blood_mac_cpu_memory_status(h,n,6)==6);
    uint64_t frames=changes?N:0;
    assert(a[3]==b[3]&&a[5]==b[5]&&a[6]==b[6]&&elapsed<1220000000ull);
    uint64_t witness[4];
    assert(blood_mac_cpu_paint_status(h,witness,4)==4);
    assert(witness[0]==b[0]&&witness[1]==b[3]);
    assert(b[0]-a[0]==frames&&b[8]-a[8]==frames&&n[3]-m[3]==frames&&trial.raster==frames);
    assert(trial.partial==(clip?frames:0));
    qsort(times,N,sizeof *times,by_time);
    printf("cells=%u clip=%d ms=%llu width=%llu height=%llu raster=%llu partial=%llu allocated=%llu copy=%llu clear=%llu installed=%llu work_us=%llu p95_us=%llu cpu_us=%llu rss=%llu footprint=%llu\n",
        changes,clip,elapsed/1000000,b[5],b[6],trial.raster,trial.partial,frames*n[0],trial.copied,
        trial.cleared,b[8]-a[8],total/1000,times[28]/1000,
        (end.ri_user_time-start.ri_user_time+end.ri_system_time-start.ri_system_time)/1000,
        end.ri_resident_size,end.ri_phys_footprint);
    fflush(stdout);
}
int main(void){
    @autoreleasepool {
        parity(1);parity(1.25);parity(2);
        setenv("BLOOD_UI_MAC_CPU_RASTER","1",1);
        const char *title="Vein damage trial";
        uint64_t h=blood_ui_open(960,680,(const uint8_t*)title,strlen(title),
            UI_WINDOW_STANDARD|UI_WINDOW_START_HIDDEN|UI_WINDOW_NO_KEY);
        assert(h);
        Grid first=grid(0,0);
        trial.bounds=CGRectNull;
        submit(h,&first);
        assert(blood_ui_set_visible(h,1)==1);
        wait_until(h,now()+300000000);
        for(unsigned rep=0;rep<3;rep++){
            unsigned cases[]={0,1,CELLS};
            for(unsigned i=0;i<3;i++){
                measure(h,cases[i],rep%2);
                measure(h,cases[i],!(rep%2));
            }
        }
        assert(blood_ui_close(h)==0);
    }
}
