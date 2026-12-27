#include "cpu_packet.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
static void *fail_alloc(size_t n,size_t size){(void)n;(void)size;return NULL;}
static void scratch_test(void){
    int owner_a=0,owner_b=0;
    VpScratchGauge a={0},b={0};
    uint32_t pixels[35*27],other[35*27];
    assert(vp_scratch_open(&a,&owner_a)&&vp_scratch_open(&b,&owner_b));
    assert(!vp_scratch_open(&a,&owner_b));
    assert(vp_fixture_observed(pixels,sizeof(pixels),35,27,false,&a,&owner_a));
    assert(vp_fixture(other,sizeof(other),35,27,false));
    assert(!memcmp(pixels,other,sizeof(pixels)));
    assert(a.valid&&a.bytes==0&&a.peak==sizeof(pixels)&&a.acquired==1&&a.released==1);
    assert(vp_fixture_observed(other,sizeof(other),35,27,true,&b,&owner_b));
    assert(b.valid&&b.acquired==1&&b.released==1&&a.acquired==1);
    VpScratchAllocation x=vp_scratch_allocate(35*27,&a,&owner_a,fail_alloc);
    assert(!x.pixels&&a.valid&&a.acquired==1&&a.released==1);
    x=vp_scratch_allocate(8,&a,&owner_a,calloc);
    VpScratchAllocation y=vp_scratch_allocate(16,&b,&owner_b,calloc);
    assert(x.pixels&&y.pixels&&a.bytes==8*sizeof(UiCpuPixel)&&b.bytes==16*sizeof(UiCpuPixel));
    VpScratchAllocation stale=x;
    vp_scratch_free(&x,&a,&owner_a);
    assert(a.valid&&a.bytes==0&&a.released==2&&b.bytes==16*sizeof(UiCpuPixel));
    x=vp_scratch_allocate(8,&a,&owner_a,calloc);
    assert(x.pixels&&x.token!=stale.token);
    assert(!vp_scratch_retired(&a,&owner_a,stale.token,8*sizeof(UiCpuPixel)));
    assert(!a.valid&&a.bytes==8*sizeof(UiCpuPixel));
    vp_scratch_free(&x,&a,&owner_a);
    assert(!a.valid&&a.bytes==8*sizeof(UiCpuPixel));
    vp_scratch_free(&y,&b,&owner_b);
    assert(b.valid&&b.bytes==0&&b.acquired==2&&b.released==2);
    assert(!vp_scratch_retired(&b,&owner_b,2,16*sizeof(UiCpuPixel)));
    assert(!b.valid&&b.bytes==0);
    VpScratchGauge foreign={0};
    assert(vp_scratch_open(&foreign,&owner_a));
    x=vp_scratch_allocate(8,&foreign,&owner_a,calloc);
    assert(!vp_scratch_retired(&foreign,&owner_b,x.token,x.bytes));
    assert(!foreign.valid&&foreign.bytes==x.bytes);
    vp_scratch_free(&x,&foreign,&owner_a);
    VpScratchGauge mismatch={0};
    assert(vp_scratch_open(&mismatch,&owner_a));
    x=vp_scratch_allocate(8,&mismatch,&owner_a,calloc);
    assert(!vp_scratch_retired(&mismatch,&owner_a,x.token,x.bytes+1));
    assert(!mismatch.valid);
    vp_scratch_free(&x,&mismatch,&owner_a);
    VpScratchGauge overflow={0};
    assert(vp_scratch_open(&overflow,&owner_a));
    overflow.acquired=UINT64_MAX;
    x=vp_scratch_allocate(8,&overflow,&owner_a,calloc);
    assert(x.pixels&&!overflow.valid&&overflow.acquired==UINT64_MAX);
    vp_scratch_free(&x,&overflow,&owner_a);
}
int main(void){
    uint32_t buf[35*27];
    assert(vp_fixture(buf,sizeof(buf),35,27,false));
    assert(vp_fixture(buf,sizeof(buf),35,27,true));
    assert(!vp_fixture(buf,sizeof(buf)-4,35,27,false));
    scratch_test();
    puts("WAYLAND_CPU_PACKET_ORACLE_OK frames=2 pixels=1890 atomic_refusal=1");
    return 0;
}
