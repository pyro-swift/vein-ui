#import "ui_abi.h"
#import <Foundation/Foundation.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
static const char *names[]={"star.fill","circle.fill","square.fill","triangle.fill","heart.fill","bolt.fill","moon.fill","sun.max.fill","flag.fill","flame.fill","cloud.fill","folder.fill","bell.fill"};
static bool frame(UiMetal *m, bool with_icon, uint32_t i) {
    char bytes[128];
    uint32_t off=with_icon?(uint32_t)strlen(names[i]):0u;
    if(off)memcpy(bytes,names[i],off);
    int n=snprintf(bytes+off,sizeof(bytes)-off,"Synthetic text %u",i);
    if(n<=0)return false;
    TextRun tr={0};tr.rect=(blood_f32x4){4,4,270,152};tr.size_milli=24*16;tr.byte_off=off;tr.byte_len=(uint32_t)n;
    tr.rgba[0]=tr.rgba[1]=tr.rgba[2]=tr.rgba[3]=255;
    IconRun ir={.rect={280,4,36,36},.clip={280,4,36,36},.byte_off=0u,.byte_len=off,.size_milli=24u*16u,.kind=UI_ICON_SYMBOL,.rgba={255u,255u,255u,255u}};
    return ui_metal_render_frame(m,NULL,0,NULL,0,with_icon?&ir:NULL,with_icon?1:0,&tr,1,(const uint8_t*)bytes,off+(uint32_t)n,NULL,0,NULL,0,NULL,0,0,UI_METAL_FRAME_OFFSCREEN)>0;
}
int main(int argc,char**argv){
    if(argc!=2|| (strcmp(argv[1],"text")&&strcmp(argv[1],"icons")))return 2;
    bool icons=!strcmp(argv[1],"icons");
    @autoreleasepool {
        UiMetal*m=ui_metal_create(NULL,320,160,2,true);if(!m)return 3;
        if(!frame(m,icons,0))return 4;
        fprintf(stderr,"BEGIN\n");sleep(6);
        for(uint32_t i=1;i<=12;i++){@autoreleasepool {
            fprintf(stderr,"STEP n=%u bytes=0 allocs=0 copies=0\n",i);
            if(!frame(m,icons,i))return 4;sleep(1);
        }}
        fprintf(stderr,"END n=12\n");
        fprintf(stderr,"DONE renders=13 drops=%llu\n",(unsigned long long)ui_metal_dropped_frames(m));
        bool ok=ui_metal_dropped_frames(m)==0u;ui_metal_destroy(m);return ok?0:5;
    }
}
