#define _POSIX_C_SOURCE 200809L
#include "../../host_linux/native/wayland_mapping_gauge.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

static int backing_fd(size_t size) {
    char path[]="/tmp/vein-mapping-gauge.XXXXXX";
    int fd=mkstemp(path);
    assert(fd>=0&&unlink(path)==0&&ftruncate(fd,(off_t)size)==0);
    return fd;
}
static void *map(WcMappingGauge *g,FrameKey owner,unsigned slot,size_t size,uint64_t *token) {
    int fd=backing_fd(size);
    void *p=wc_map_owned(g,owner,slot,fd,size,token);
    assert(close(fd)==0&&p!=MAP_FAILED);
    /* Access the owned mapping before teardown; no physical residency claim. */
    ((volatile unsigned char*)p)[0]=42;
    return p;
}
int main(void) {
    FrameKey a={9,8,7,6,5,0,0},b=a;b.window++;
    WcMappingGauge ga={0},gb={0},overflow={0},bounds={0},failed={0};
    assert(wc_mapping_gauge_open(&ga,a)&&wc_mapping_gauge_open(&gb,b));
    assert(!wc_mapping_gauge_open(&ga,b));
    uint64_t ta=0,tb=0,tc=0,td=0;
    void *pa=map(&ga,a,0,4096,&ta),*pb=map(&ga,a,1,8192,&tb);
    void *pc=map(&gb,b,0,4096,&tc);
    assert(ta!=tb&&ga.mapped_bytes==12288&&ga.peak_mapped_bytes==12288&&ga.acquired==2&&ga.released==0);
    assert(gb.mapped_bytes==4096&&gb.acquired==1&&gb.released==0);
    assert(!wc_mapping_gauge_acquire(&ga,a,0,4096,&td)&&!td);
    assert(!wc_mapping_gauge_release(&ga,b,0,ta,4096));
    assert(!wc_mapping_gauge_release(&ga,a,0,ta,4095));
    assert(wc_unmap_owned(&ga,a,0,pa,4096,ta));
    assert(ga.mapped_bytes==8192&&ga.released==1&&gb.mapped_bytes==4096);
    assert(!wc_mapping_gauge_release(&ga,a,0,ta,4096));
    void *pd=map(&ga,a,0,4096,&td);
    assert(td>tb&&td!=ta&&!wc_mapping_gauge_release(&ga,a,0,ta,4096));
    assert(wc_unmap_owned(&ga,a,0,pd,4096,td)&&wc_unmap_owned(&ga,a,1,pb,8192,tb));
    assert(wc_mapping_gauge_close(&ga,a)&&wc_mapping_gauge_balanced(&ga));
    assert(!wc_mapping_gauge_close(&ga,a)&&!wc_mapping_gauge_acquire(&ga,a,0,4096,&td));
    assert(ga.mapped_bytes==0&&ga.acquired==3&&ga.released==3&&gb.mapped_bytes==4096);
    assert(wc_unmap_owned(&gb,b,0,pc,4096,tc)&&wc_mapping_gauge_close(&gb,b));
    assert(wc_mapping_gauge_balanced(&gb));

    assert(wc_mapping_gauge_open(&overflow,a));
    overflow.acquired=UINT64_MAX;
    assert(!wc_mapping_gauge_acquire(&overflow,a,0,4096,&ta)&&!ta&&overflow.mapped_bytes==0);
    assert(wc_mapping_gauge_open(&bounds,a));
    assert(!wc_mapping_gauge_acquire(&bounds,a,WC_SLOT_COUNT,4096,&ta));
    assert(!wc_mapping_gauge_acquire(&bounds,a,0,(size_t)WC_MAX_BYTES+1,&ta));
    bounds.mapped_bytes=(uint64_t)WC_SLOT_COUNT*WC_MAX_BYTES;
    assert(!wc_mapping_gauge_acquire(&bounds,a,0,4096,&ta)&&!ta);
    bounds.mapped_bytes=0;
    assert(wc_mapping_gauge_close(&bounds,a)&&wc_mapping_gauge_balanced(&bounds));
    assert(!wc_mapping_gauge_close(&overflow,a)&&!wc_mapping_gauge_balanced(&overflow));

    assert(wc_mapping_gauge_open(&failed,b));
    assert(wc_map_owned(&failed,b,0,-1,4096,&tc)==MAP_FAILED&&failed.acquired==0&&failed.valid);
    pc=map(&failed,b,0,4096,&tc);
    /* Failed unmap must stay unbalanced, not silently reset the gauge. */
    assert(!wc_unmap_owned(&failed,b,0,MAP_FAILED,4096,tc));
    assert(!failed.valid&&failed.mapped_bytes==4096&&failed.released==0);
    assert(wc_unmap_owned(&failed,b,0,pc,4096,tc));
    assert(!wc_mapping_gauge_close(&failed,b)&&!wc_mapping_gauge_balanced(&failed));
    assert(failed.mapped_bytes==4096); /* last known, explicitly unavailable */
    uint64_t disabled_token=99;
    void *disabled=map(NULL,a,0,4096,&disabled_token);
    assert(!disabled_token&&wc_unmap_owned(NULL,a,0,disabled,4096,disabled_token));
    puts("WAYLAND_MAPPING_GAUGE_OK real_maps=6 owners=2 stale_duplicate_overflow=1 failure_retained=1 disabled=1");
}
