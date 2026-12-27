/* Isolated actual CPU resize/paint routines, with the Win32 pixel transfer seam
 * replaced by an owned deterministic fake. Native WM_PAINT is tested separately. */
#define CHECK(x) do { if (!(x)) { fprintf(stderr,"CPU_RESIZE_FAIL line=%d: %s\n",__LINE__,#x); exit(1); } } while(0)
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdio.h>
typedef void *HWND, *HDC;
typedef unsigned char Pixel;
typedef void UiText;
typedef enum { UI_CPU_NOT_SELECTED, UI_CPU_PACKET_ACCEPTED, UI_CPU_PAINT_ACCEPTED,
    UI_CPU_UNSUPPORTED, UI_CPU_MALFORMED, UI_CPU_ALLOCATION_FAILED, UI_CPU_HOST_MISMATCH } UiCpuResult;
typedef struct { long left, top, right, bottom; } RECT;
typedef struct { unsigned biSize; long biWidth, biHeight; unsigned biPlanes, biBitCount, biCompression; } BITMAPINFOHEADER;
typedef struct { BITMAPINFOHEADER bmiHeader; } BITMAPINFO;
#define BI_RGB 0
#define DIB_RGB_COLORS 0
#define SRCCOPY 0
#define FALSE 0
static RECT client={0,0,8,6};
static bool visible=true,iconic;
static bool IsWindowVisible(HWND hwnd) { CHECK(hwnd);return visible; }
static bool IsIconic(HWND hwnd) { CHECK(hwnd);return iconic; }
static unsigned stretches;
static int sw,sh,dw,dh;
static bool GetClientRect(HWND hwnd, RECT *r) { CHECK(hwnd); *r=client; return true; }
static bool InvalidateRect(HWND hwnd, void *r, int erase) { CHECK(hwnd&&!r&&!erase);return true; }
static int StretchDIBits(HDC dc,int x,int y,int w,int h,int sx,int sy,int srcw,int srch,
    const void *bits,const BITMAPINFO *bi,int usage,int raster) {
    CHECK(dc&&bits&&!x&&!y&&!sx&&!sy&&!usage&&!raster);
    CHECK(bi->bmiHeader.biWidth==srcw&&bi->bmiHeader.biHeight==-srch);
    CHECK(*(const uint32_t*)bits==0xff775533u);
    stretches++;sw=srcw;sh=srch;dw=w;dh=h;return h;
}
#include "resize_impl.inc"
int main(void) {
    UiCpu cpu={.hwnd=(HWND)1,.w=8,.h=6,.scale=1,.last=UI_CPU_PACKET_ACCEPTED,.geometry=1,.sequence=1,.front_sequence=1};
    cpu.front=(Bitmap){.dib=malloc(8*6*4),.w=8,.h=6,.scale=1};
    cpu.offscreen=(Bitmap){.dib=malloc(8*6*4),.w=8,.h=6,.scale=1};
    CHECK(cpu.front.dib&&cpu.offscreen.dib);
    *cpu.front.dib=0xff775533u;
    uint64_t witness[5];
    /* Both PACKET_ACCEPTED and PAINT_ACCEPTED demote on scale/visibility/rect mismatch. */
    CHECK(ui_cpu_paint_witness(&cpu,1.25f,witness,5)==5&&witness[0]==UI_CPU_HOST_MISMATCH&&!witness[1]);
    cpu.front_sequence=++cpu.sequence;cpu.last=UI_CPU_PACKET_ACCEPTED;
    CHECK(ui_cpu_paint_witness(&cpu,1,witness,5)==5&&witness[0]==UI_CPU_PACKET_ACCEPTED);
    visible=false;
    CHECK(ui_cpu_paint_witness(&cpu,1,witness,5)==5&&witness[0]==UI_CPU_HOST_MISMATCH&&!witness[1]);
    visible=true;cpu.front_sequence=++cpu.sequence;cpu.last=UI_CPU_PACKET_ACCEPTED;
    CHECK(ui_cpu_paint(&cpu,(void*)1)&&cpu.paint_count==1&&cpu.last==UI_CPU_PAINT_ACCEPTED);
    for(int i=0;i<3;i++){
        CHECK(ui_cpu_paint_witness(&cpu,1,witness,5)==5&&witness[0]==UI_CPU_PAINT_ACCEPTED);
        visible=(i!=0);iconic=(i==1);
        float check_scale=(i==2)?1.25f:1.0f;
        CHECK(ui_cpu_paint_witness(&cpu,check_scale,witness,5)==5&&witness[0]==UI_CPU_HOST_MISMATCH);
        visible=true;iconic=false;
        CHECK(ui_cpu_paint_witness(&cpu,1,witness,5)==5&&witness[0]==UI_CPU_HOST_MISMATCH&&!witness[1]);
        cpu.front_sequence=++cpu.sequence;cpu.last=UI_CPU_PACKET_ACCEPTED;
        CHECK(ui_cpu_paint(&cpu,(void*)1)&&cpu.last==UI_CPU_PAINT_ACCEPTED);
    }
    const uint64_t initial=cpu.paint_count;
    client.right=10;client.bottom=9;
    CHECK(ui_cpu_resize(&cpu,10,9,1));
    CHECK(!cpu.offscreen.dib&&cpu.front_sequence==0&&cpu.last==UI_CPU_HOST_MISMATCH);
    CHECK(ui_cpu_paint(&cpu,(void*)1)); /* RED: resize formerly discarded last pixels */
    CHECK(sw==8&&sh==6&&dw==10&&dh==9&&cpu.paint_count==initial&&cpu.last==UI_CPU_HOST_MISMATCH);
    client.right=8;client.bottom=6;
    CHECK(ui_cpu_resize(&cpu,8,6,1)&&ui_cpu_paint(&cpu,(void*)1));
    CHECK(cpu.paint_count==initial&&cpu.last==UI_CPU_HOST_MISMATCH); /* same size is still stale */
    free(cpu.front.dib);
    cpu.front=(Bitmap){.dib=malloc(8*6*4),.w=8,.h=6,.scale=1};
    CHECK(cpu.front.dib);*cpu.front.dib=0xff775533u;
    cpu.sequence++;cpu.front_sequence=cpu.sequence;cpu.last=UI_CPU_PACKET_ACCEPTED;
    CHECK(ui_cpu_paint(&cpu,(void*)1)&&cpu.paint_count==initial+1&&cpu.last==UI_CPU_PAINT_ACCEPTED);
    client.right=9;client.bottom=7; /* HWND changed before the resize callback */
    CHECK(ui_cpu_paint(&cpu,(void*)1)&&cpu.paint_count==initial+1&&cpu.front_sequence==0&&cpu.last==UI_CPU_HOST_MISMATCH);
    free(cpu.front.dib);
    cpu.front=(Bitmap){.dib=malloc(8*6*4),.w=8,.h=6,.scale=1};
    CHECK(cpu.front.dib);*cpu.front.dib=0xff775533u;
    cpu.sequence++;cpu.front_sequence=cpu.sequence;cpu.last=UI_CPU_PACKET_ACCEPTED;
    client.right=8;client.bottom=6;
    CHECK(ui_cpu_paint(&cpu,(void*)1)&&cpu.paint_count==initial+2&&cpu.last==UI_CPU_PAINT_ACCEPTED);
    /* Hide discards front.dib so WM_PAINT on restore never blits stale pre-hide pixels. */
    ui_cpu_hide(&cpu);
    CHECK(!cpu.front.dib&&!cpu.offscreen.dib&&!cpu.front_sequence&&cpu.last==UI_CPU_HOST_MISMATCH);
    const unsigned stretches_before_restore=stretches;
    CHECK(!ui_cpu_paint(&cpu,(void*)1)&&stretches==stretches_before_restore&&cpu.paint_count==initial+2);
    cpu.front=(Bitmap){.dib=malloc(8*6*4),.w=8,.h=6,.scale=1};
    CHECK(cpu.front.dib);*cpu.front.dib=0xff775533u;
    cpu.sequence++;cpu.front_sequence=cpu.sequence;cpu.last=UI_CPU_PACKET_ACCEPTED;
    CHECK(ui_cpu_paint(&cpu,(void*)1)&&cpu.paint_count==initial+3&&cpu.last==UI_CPU_PAINT_ACCEPTED);
    client.right=0;client.bottom=0; /* zero client, native WM_SIZE can be skipped */
    CHECK(!ui_cpu_paint(&cpu,(void*)1)&&cpu.front_sequence==0&&cpu.last==UI_CPU_HOST_MISMATCH);
    CHECK(!cpu.front.dib&&!cpu.offscreen.dib);
    client.right=8;client.bottom=6; /* restore same size without callback */
    CHECK(!ui_cpu_paint(&cpu,(void*)1)&&cpu.paint_count==initial+3&&cpu.last==UI_CPU_HOST_MISMATCH);
    client.right=0;client.bottom=0;
    CHECK(!ui_cpu_resize(&cpu,0,0,1)&&!cpu.front.dib&&!cpu.offscreen.dib);
    CHECK(cpu.w==8&&cpu.h==6);
    CHECK(!ui_cpu_paint(&cpu,(void*)1)&&stretches==stretches_before_restore+1);
    // WM_SIZE rounds logical extents. Recover the exact client for odd backings.
    client.right=561;client.bottom=401;
    CHECK(ui_cpu_resize(&cpu,281,201,2));
    CHECK(cpu.w==561&&cpu.h==401);
    client.right=562;client.bottom=402;
    const uint64_t epoch=cpu.geometry;
    CHECK(ui_cpu_resize(&cpu,281,201,2)&&cpu.w==562&&cpu.h==402&&cpu.geometry>epoch);
    client.right=563;client.bottom=403;
    CHECK(ui_cpu_resize(&cpu,281,201,2)&&cpu.w==562&&cpu.h==402);
    client.right=1;client.bottom=1;
    CHECK(ui_cpu_resize(&cpu,1,1,3)&&cpu.w==1&&cpu.h==1);
    client.right=351;client.bottom=251;
    CHECK(ui_cpu_resize(&cpu,281,201,1.25f)&&cpu.w==351&&cpu.h==251);
    client.right=352;client.bottom=252;
    CHECK(ui_cpu_resize(&cpu,282,202,1.25f)&&cpu.w==352&&cpu.h==252);
    client.right=8192;client.bottom=600;
    CHECK(ui_cpu_resize(&cpu,6554,480,1.25f)&&cpu.w==8192&&cpu.h==600);
    client.right=8193;
    CHECK(!ui_cpu_resize(&cpu,6554,480,1.25f)&&cpu.w==8192&&cpu.h==600&&cpu.last==UI_CPU_HOST_MISMATCH);
    client.right=8192;client.bottom=3000;
    CHECK(!ui_cpu_resize(&cpu,6554,2400,1.25f)&&cpu.w==8192&&cpu.h==600&&cpu.last==UI_CPU_HOST_MISMATCH);
    puts("CPU_RESIZE_PORTABLE_OK visual_fallback=1 stale_authority=0 invalid_released=1");
}
