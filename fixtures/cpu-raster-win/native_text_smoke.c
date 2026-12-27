/* Independent Windows strict text proof using the native shared DWrite atlas.
 * No HWND, GPU, clipboard or system changes. */
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ui_win.h"
#include "../../pkg/ui/ui_clips.h"
/* White-box residency checks against the actual staged CPU renderer.
 * Link this translation unit instead of a second copy of cpu_win.c. */
#include "../../pkg/ui/win/cpu_win.c"

enum { W=320, H=96, WORDS=W*H };
static TextRun run(const char *s,uint32_t face,float width) {
    TextRun a={0};
    a.rect=(blood_f32x4){8,8,width,24};
    a.rgba[0]=255; a.rgba[1]=255; a.rgba[2]=255; a.rgba[3]=255;
    a.size_milli=16u*16u;
    a.face=face;
    a.byte_len=(uint32_t)strlen(s);
    return a;
}
static UiCpuResult paint(UiCpu *c,const char *s,TextRun a) {
    return ui_cpu_submit(c,false,NULL,0,&a,1,(const uint8_t*)s,strlen(s),NULL,0,NULL,0,0,0,0);
}
static void read_pixels(UiCpu *c,uint32_t *p) {
    assert(!c->offscreen.pixels && c->offscreen.dib);
    assert(ui_cpu_read_pixels(c,(uint8_t*)p,WORDS*4u)==WORDS*4u);
}
static uint32_t ink_pixels(const uint32_t *p) {
    uint32_t count=0;
    for(unsigned i=0;i<WORDS;i++) if(p[i]!=p[WORDS-1]) count++;
    return count;
}
static void positive(UiCpu *c,const char *s,uint32_t face,float width,const char *label) {
    TextRun a=run(s,face,width);
    UiCpuResult rc=paint(c,s,a);
    if(rc!=UI_CPU_PACKET_ACCEPTED){fprintf(stderr,"FAIL %s: %u\n",label,(unsigned)rc);abort();}
    uint32_t px[WORDS]; read_pixels(c,px);
    uint32_t ink=ink_pixels(px);
    printf("%s face=%u ink=%u\n",label,face,ink);
    assert(ink>0);
}
static void refused(UiCpu*c,const char*s,uint32_t face,UiCpuResult want,const uint32_t*old) {
    TextRun a=run(s,face,260);
    UiCpuResult rc=paint(c,s,a);
    if(rc!=want){fprintf(stderr,"FAIL refusal want=%u got=%u\n",(unsigned)want,(unsigned)rc);abort();}
    uint32_t px[WORDS];read_pixels(c,px);assert(!memcmp(px,old,sizeof(px)));
}
static void retained_scratch(UiCpu *c) {
    QuadInst q={0};
    q.rect=(blood_f32x4){0,0,W,H};
    q.fill=ui_f16x4(1,0,0,1);
    uint32_t px[WORDS];
    uint64_t seq=c->sequence;
    /* Every accepted frame contains only the final DIB. Fully opaque red
     * provides an independent exact BGRA oracle at every pixel. */
    for(unsigned i=0;i<3;i++) {
        assert(ui_cpu_submit(c,false,&q,1,NULL,0,NULL,0,NULL,0,NULL,0,0,0,0)==UI_CPU_PACKET_ACCEPTED);
        seq++;
        assert(c->offscreen.w==W && c->offscreen.h==H && c->sequence==seq);
        read_pixels(c,px);
        for(unsigned j=0;j<WORDS;j++)assert(px[j]==0xffff0000u);
    }
    /* An invalid packet leaves the exact accepted DIB and sequence alone. */
    uint32_t *dib=c->offscreen.dib;
    assert(ui_cpu_submit(c,false,&q,513,NULL,0,NULL,0,NULL,0,NULL,0,0,0,0)==UI_CPU_MALFORMED);
    assert(c->offscreen.dib==dib && c->sequence==seq);
    read_pixels(c,px);
    for(unsigned j=0;j<WORDS;j++)assert(px[j]==0xffff0000u);
    assert(ui_cpu_resize(c,W/2,H/2,1.0f));
    assert(!c->front.pixels && !c->front.dib && !c->offscreen.pixels && !c->offscreen.dib);
    assert(ui_cpu_read_pixels(c,(uint8_t*)px,sizeof(px))==0u);
    assert(ui_cpu_resize(c,W,H,1.0f));
    assert(ui_cpu_submit(c,false,&q,1,NULL,0,NULL,0,NULL,0,NULL,0,0,0,0)==UI_CPU_PACKET_ACCEPTED);
    assert(c->sequence==seq+1u);
    read_pixels(c,px);
    for(unsigned j=0;j<WORDS;j++)assert(px[j]==0xffff0000u);
    printf("CPU_LINEAR_SCRATCH_RELEASED bytes_per_bitmap=%zu\n",(size_t)WORDS*sizeof(Pixel));
}
/* The full raster is the oracle: clipping must preserve exactly the original
 * coverage at selected backing pixel centers, and change no other pixel. */
static void fractional_clip(UiText *t, unsigned logical_w, unsigned logical_h, float scale) {
    UiCpu *c=ui_cpu_create(NULL,t,logical_w,logical_h,scale);assert(c);
    unsigned w=(unsigned)c->w,h=(unsigned)c->h;
    size_t count=(size_t)w*h, bytes=count*sizeof(uint32_t);
    uint32_t *full=malloc(bytes),*px=malloc(bytes);assert(full&&px);
    const char *text="Visible";
    TextRun a=run(text,0,100);
    assert(paint(c,text,a)==UI_CPU_PACKET_ACCEPTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)full,bytes)==bytes);
    uint32_t bg=full[count-1];unsigned ix=0,iy=0;
    for(unsigned y=1;y<h&&!ix;y++)for(unsigned x=1;x<w;x++)if(full[(size_t)y*w+x]!=bg){ix=x;iy=y;break;}
    assert(ix&&iy);
    const float x=((float)ix+.5f)/scale,y=((float)iy+.5f)/scale;
    /* ≤0.5pt in both axes, containing exactly one actual ink pixel center. */
    a.clip=(blood_f32x4){x-.125f,y-.125f,.25f,.25f};
    assert(paint(c,text,a)==UI_CPU_PACKET_ACCEPTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)px,bytes)==bytes);
    for(size_t i=0;i<count;i++)assert(px[i]==(i==(size_t)iy*w+ix?full[i]:bg));
    /* Indexed parent clip intersects the same original box, retaining the same pixel. */
    ClipRect parent={.rect=a.clip};
    uint32_t index=0;a.align|=UI_RUN_CLIP_INDEX;memcpy(&a.clip,&index,sizeof(index));
    assert(ui_cpu_submit(c,false,NULL,0,&a,1,(const uint8_t*)text,strlen(text),NULL,0,&parent,1,0,0,0)==UI_CPU_PACKET_ACCEPTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)px,bytes)==bytes);
    for(size_t i=0;i<count;i++)assert(px[i]==(i==(size_t)iy*w+ix?full[i]:bg));
    /* At 2x, exactly half a point spans one backing pixel wide. */
    a=run(text,0,100);
    a.clip=(blood_f32x4){x-.25f,8,.5f,24};
    assert(paint(c,text,a)==UI_CPU_PACKET_ACCEPTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)px,bytes)==bytes);
    for(size_t i=0;i<count;i++)assert(px[i]==(i%w==ix?full[i]:bg));
    /* Positive but no center, and explicit zero area, are both valid no-ops. */
    a.clip=(blood_f32x4){x+.05f,y+.05f,.1f,.1f};
    assert(paint(c,text,a)==UI_CPU_PACKET_ACCEPTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)px,bytes)==bytes);
    for(size_t i=0;i<count;i++)assert(px[i]==bg);
    a.clip=(blood_f32x4){x,y,0,.25f};
    assert(paint(c,text,a)==UI_CPU_PACKET_ACCEPTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)px,bytes)==bytes);
    for(size_t i=0;i<count;i++)assert(px[i]==bg);
    /* A malformed clip must still leave the accepted frame unchanged. */
    a.clip=(blood_f32x4){x,y,NAN,.25f};
    assert(paint(c,text,a)==UI_CPU_MALFORMED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)px,bytes)==bytes);
    for(size_t i=0;i<count;i++)assert(px[i]==bg);
    printf("POSITIVE_SUBPIXEL_CLIP_PIXEL_ORACLE_OK scale=%.2f backing=%ux%u\n",scale,w,h);
    free(full);free(px);ui_cpu_destroy(c);
}
/* Independent line oracle: the wrapped packet must equal two explicitly
 * placed single-line packets using the face's measured pitch and baseline.
 * Both routes use the existing native atlas and exact CPU pixel clip. */
static void wrapped_plain(UiText *t,float scale,bool narrow) {
    UiCpu *c=ui_cpu_create(NULL,t,160,80,scale);assert(c);
    size_t n=(size_t)c->w*c->h,bytes=n*sizeof(uint32_t);
    uint32_t *actual=malloc(bytes),*oracle=malloc(bytes);assert(actual&&oracle);
    const char *word=narrow?"M":"MMMM";
    const char *text=narrow?"MM":"MMMM MMMM";
    uint32_t len=(uint32_t)strlen(word),second=narrow?len:len+1u;
    float fm[4]={0};assert(ui_text_font_metrics(t,12.f,0,fm));
    float pitch=fm[0]+fm[1]+fm[2];
    float wide=ui_text_measure(t,scale,(const uint8_t*)word,len,12.f,0,NULL,0);
    assert(pitch>0.f&&wide>0.f);
    float width=wide+(narrow?.25f:2.f);
    TextRun a=run(text,0,width);a.size_milli=12u*16u;
    a.rect[3]=pitch*2.f;
    assert(a.rect[3]>26.4f);
    assert(paint(c,text,a)==UI_CPU_PACKET_ACCEPTED); /* RED on the original height guard */
    assert(ui_cpu_read_pixels(c,(uint8_t*)actual,bytes)==bytes);
    TextRun lines[2]={a,a};
    lines[0].byte_len=len;lines[1].byte_len=len;lines[1].byte_off=second;
    lines[0].rect[1]+=fm[2]*.5f;lines[1].rect[1]+=pitch+fm[2]*.5f;
    lines[0].rect[3]=lines[1].rect[3]=pitch;
    assert(ui_cpu_submit(c,false,NULL,0,lines,2,(const uint8_t*)text,strlen(text),NULL,0,NULL,0,0,0,0)==UI_CPU_PACKET_ACCEPTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)oracle,bytes)==bytes);
    assert(!memcmp(actual,oracle,bytes));
    uint32_t bg=oracle[n-1];unsigned upper=0,lower=0;
    for(unsigned y=0;y<(unsigned)c->h;y++)for(unsigned x=0;x<(unsigned)c->w;x++){
        if(oracle[(size_t)y*c->w+x]!=bg){if((float)y/scale<8.f+pitch)upper++;else lower++;}
    }
    assert(upper&&lower);
    // The owner-reported 12pt/29.538pt case is a two-line box on the measured face.
    if(!narrow&&fabsf(pitch*2.f-29.538f)<.25f){
        a.rect[3]=29.538f;
        assert(paint(c,text,a)==UI_CPU_PACKET_ACCEPTED);
        assert(ui_cpu_read_pixels(c,(uint8_t*)actual,bytes)==bytes&&!memcmp(actual,oracle,bytes));
    }
    // Unsupported alignment and partially visible omitted lines remain atomic refusals.
    a.rect[3]=pitch*2.f;a.align=2u;
    assert(paint(c,text,a)==UI_CPU_UNSUPPORTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)actual,bytes)==bytes&&!memcmp(actual,oracle,bytes));
    a.align=0u;a.rect[3]=fmaxf(26.5f,pitch*1.85f);
    assert(a.rect[3]<pitch*2.f-.5f/scale);
    assert(paint(c,text,a)==UI_CPU_UNSUPPORTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)actual,bytes)==bytes&&!memcmp(actual,oracle,bytes));
    // Primary-face ascent is not proof that fallback glyph ink is outside
    // the clip. More nonblank text beyond the admitted two lines must refuse.
    if(!narrow){
        const char *overflow="MMMM MMMM \xe4\xb8\xad\xe6\x96\x87";
        TextRun extra=run(overflow,0,width);extra.size_milli=12u*16u;
        extra.rect[3]=pitch*2.f;
        assert(paint(c,overflow,extra)==UI_CPU_UNSUPPORTED);
        assert(ui_cpu_read_pixels(c,(uint8_t*)actual,bytes)==bytes&&!memcmp(actual,oracle,bytes));
    }
    // A size below the existing 6pt emitter floor keeps its original guard.
    TextRun tiny=run("M",0,width);tiny.size_milli=5u*16u;tiny.rect[3]=12.f;
    assert(paint(c,"M",tiny)==UI_CPU_UNSUPPORTED);
    assert(ui_cpu_read_pixels(c,(uint8_t*)actual,bytes)==bytes&&!memcmp(actual,oracle,bytes));
    printf("WRAPPED_PLAIN_TEXT_PIXEL_ORACLE_OK scale=%.2f narrow=%d height=%.3f lines=2 ink=%u/%u\n",scale,(int)narrow,pitch*2.f,upper,lower);
    free(actual);free(oracle);ui_cpu_destroy(c);
}
int main(void) {
    assert(ui_text_test_cluster_ownership());
    puts("LTR_CLUSTER_OWNERSHIP_AND_TRUNCATION_OK");
    UiText*t=ui_text_create(1.0f);assert(t);
    UiCpu*c=ui_cpu_create(NULL,t,W,H,1.0f);assert(c);
    retained_scratch(c);
    positive(c,"Activity",0,260,"regular");
    positive(c,"Activity",1,260,"medium");
    positive(c,"PID 1024",UI_FACE_MONO,260,"mono");
    positive(c,"Memory \xe4\xb8\xad\xe6\x96\x87",0,260,"CJK/fallback");
    positive(c,"CPU \xc2\xb7 GPU \xe2\x86\x92",1,260,"middle-dot/arrow");
    positive(c,"An ordinary very long Activity process name",1,80,"ellipsis");
    uint32_t old[WORDS], px[WORDS];read_pixels(c,old);
    /* At 21pt, a wide W cannot precede the ellipsis. Compare the actual
     * retained raster against a directly emitted U+2026 in the same box. */
    assert(paint(c,"WWWWWW",run("WWWWWW",1,21))==UI_CPU_PACKET_ACCEPTED);
    read_pixels(c,old);
    assert(paint(c,"\xe2\x80\xa6",run("\xe2\x80\xa6",1,21))==UI_CPU_PACKET_ACCEPTED);
    read_pixels(c,px);assert(ink_pixels(px)>0 && !memcmp(old,px,sizeof(px)));
    puts("ELLIPSIS_ONLY_EXACT_RASTER_OK");
    TextRun spaces=run(" \xc2\xa0 ",0,260);
    assert(paint(c," \xc2\xa0 ",spaces)==UI_CPU_PACKET_ACCEPTED);
    read_pixels(c,px);assert(ink_pixels(px)==0);
    TextRun clip=run("Clip",0,260);
    clip.clip=(blood_f32x4){300,60,10,10};
    assert(paint(c,"Clip",clip)==UI_CPU_PACKET_ACCEPTED);
    read_pixels(c,px);assert(ink_pixels(px)==0);
    positive(c,"Previous accepted",0,260,"retained-frame");
    read_pixels(c,old);
    TextRun sentinel=run("Visible",0,260);
    sentinel.align|=UI_RUN_CLIP_INDEX;
    uint32_t no_clip=UI_NO_CLIP;
    memcpy(&sentinel.clip,&no_clip,sizeof(no_clip));
    assert(paint(c,"Visible",sentinel)==UI_CPU_MALFORMED);
    read_pixels(c,px);assert(!memcmp(px,old,sizeof(px)));
    sentinel.align|=UI_RUN_BANDED;
    assert(paint(c,"Visible",sentinel)==UI_CPU_PACKET_ACCEPTED);
    read_pixels(c,px);assert(ink_pixels(px)>0);
    positive(c,"Previous accepted",0,260,"retained-frame-after-sentinel");
    read_pixels(c,old);
    refused(c,"Bad face",UI_FACE_ICON,UI_CPU_UNSUPPORTED,old);
    refused(c,"\xc0\xaf",0,UI_CPU_MALFORMED,old);
    refused(c,"e\xcc\x81",0,UI_CPU_UNSUPPORTED,old);
    refused(c,"\xd7\x90",0,UI_CPU_UNSUPPORTED,old);
    refused(c,"\xf0\x9f\x98\x80",0,UI_CPU_UNSUPPORTED,old);
    refused(c,"\xe2\x80\x8d",0,UI_CPU_UNSUPPORTED,old);
    refused(c,"\xcd\xb8",0,UI_CPU_UNSUPPORTED,old);
    ui_text_test_fail_raster(t,2);
    refused(c,"Failed second glyph",1,UI_CPU_UNSUPPORTED,old);
    positive(c,"Fresh recovery",1,260,"fresh-recovery");
    ui_cpu_destroy(c);
    fractional_clip(t,W/2,H/2,2.0f);
    fractional_clip(t,257,77,1.25f); // odd-width physical backing
    wrapped_plain(t,1.f,false);
    wrapped_plain(t,1.25f,false);
    wrapped_plain(t,2.f,false);
    wrapped_plain(t,2.f,true);
    ui_text_destroy(t);
    puts("WIN_CPU_STRICT_TEXT_OK");return 0;
}
