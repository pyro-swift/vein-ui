// Compare registered-font tight advance-box ink with its wider reference on the native renderer.
#import <Foundation/Foundation.h>
#import <CoreText/CoreText.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "ui_abi.h"
#define REQUIRE(x) do { if (!(x)) { fprintf(stderr,"failed line=%d %s\n",__LINE__,#x); exit(1); } } while (0)
static void ink(UiMetal *m,const char *text,float width,uint8_t *pixels,size_t cap) {
    TextRun run={0};
    run.rect=(blood_f32x4){20,8,width,32}; run.byte_len=(uint32_t)strlen(text);
    run.size_milli=18*64; run.face=16; memset(run.rgba,255,4);
    REQUIRE(ui_metal_render_frame(m,NULL,0,NULL,0,NULL,0,&run,1,(const uint8_t*)text,strlen(text),NULL,0,NULL,0,NULL,0,0,
        UI_METAL_FRAME_OFFSCREEN|UI_METAL_FRAME_NO_GLYPH_BUDGET)>0);
    REQUIRE(ui_metal_read_pixels(m,pixels,cap)==cap);
}
// Independent CoreText reference with the requested pinned variable axis.
static CTFontRef reference(const char *path, int weight) {
    NSURL *url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];
    CFArrayRef descs=CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url);
    REQUIRE(descs && CFArrayGetCount(descs)>0);
    int32_t tag=0x77676874;
    CFNumberRef identifier=CFNumberCreate(NULL,kCFNumberSInt32Type,&tag);
    CTFontDescriptorRef desc=CTFontDescriptorCreateCopyWithVariation(CFArrayGetValueAtIndex(descs,0),identifier,weight);
    REQUIRE(desc);
    CTFontRef font=CTFontCreateWithFontDescriptor(desc,18,NULL); REQUIRE(font);
    NSString *family=CFBridgingRelease(CTFontCopyFamilyName(font));
    NSString *name=CFBridgingRelease(CTFontCopyPostScriptName(font));
    REQUIRE([family isEqualToString:@"Inter"]);
    printf("CORETEXT family=%s face=%s weight=%d size=18\n",family.UTF8String,name.UTF8String,weight);
    CFRelease(desc);CFRelease(identifier);CFRelease(descs);
    return font;
}
static float reference_width(CTFontRef font,const char *s,bool print_fallback) {
    NSAttributedString *a=[[NSAttributedString alloc] initWithString:[NSString stringWithUTF8String:s]
        attributes:@{(__bridge NSString*)kCTFontAttributeName:(__bridge id)font}];
    CTLineRef line=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)a);REQUIRE(line);
    if(print_fallback){
        CFArrayRef runs=CTLineGetGlyphRuns(line);
        for(CFIndex i=0;i<CFArrayGetCount(runs);i++){
            CTRunRef run=CFArrayGetValueAtIndex(runs,i);
            CTFontRef f=CFDictionaryGetValue(CTRunGetAttributes(run),kCTFontAttributeName);
            NSString *family=CFBridgingRelease(CTFontCopyFamilyName(f));
            NSURL *url=CFBridgingRelease(CTFontCopyAttribute(f,kCTFontURLAttribute));
            if (![family isEqualToString:@"Inter"]) REQUIRE([url.path hasPrefix:@"/System/Library/"] || [url.path hasPrefix:@"/Library/Apple/System/Library/"]);
            printf("CORETEXT fallback=%s glyphs=%ld\n",family.UTF8String,(long)CTRunGetGlyphCount(run));
        }
    }
    float width=CTLineGetTypographicBounds(line,NULL,NULL,NULL);CFRelease(line);return width;
}
int main(int argc,char **argv) {@autoreleasepool{
    REQUIRE(argc==2);
    CTFontRef regular=reference(argv[1],400), medium=reference(argv[1],500);
    for (int i=0;i<3;i++) {
        float scale=(float[]){1,1.25,2}[i];
        UiMetal *m=ui_metal_create(NULL,320,64,scale,true); REQUIRE(m);
        REQUIRE(ui_metal_register_face(m,16,(const uint8_t*)argv[1],strlen(argv[1]),0));
        REQUIRE(ui_metal_register_face(m,17,(const uint8_t*)argv[1],strlen(argv[1]),1));
        const char *probe="MmmmW";
        REQUIRE(fabsf(ui_metal_measure_text(m,(const uint8_t*)probe,strlen(probe),18,16,NULL,0)-reference_width(regular,probe,false))<0.05f);
        REQUIRE(fabsf(ui_metal_measure_text(m,(const uint8_t*)probe,strlen(probe),18,17,NULL,0)-reference_width(medium,probe,false))<0.05f);
        const size_t bytes=(size_t)(320*scale)*(size_t)(64*scale)*4;
        uint8_t *tight=malloc(bytes), *wide=malloc(bytes); REQUIRE(tight&&wide);
        const char *samples[]={"jÅ","Latin 中文 👩‍💻"};
        for (int k=0;k<2;k++) {
            const char *s=samples[k];
            float advance=ui_metal_measure_text(m,(const uint8_t*)s,strlen(s),18,16,NULL,0);
            REQUIRE(advance>0 && fabsf(advance-reference_width(regular,s,i==0 && k==1))<0.05f);
            ink(m,s,advance,tight,bytes); ink(m,s,advance+24,wide,bytes);
            unsigned lost=0,changed=0,covered=0,maxLoss=0;
            for(size_t j=3;j<bytes;j+=4) { if(wide[j]>0)covered++; if(wide[j]>tight[j]) { lost++; unsigned loss=(unsigned)wide[j]-tight[j];if(loss>maxLoss)maxLoss=loss; } if(wide[j]!=tight[j])changed++; }
            printf("NATIVE INK scale=%.2f label=%s advance=%.5f covered=%u lost=%u changed=%u max_alpha_loss=%u\n",scale,s,advance,covered,lost,changed,maxLoss);
            REQUIRE(covered>0 && lost<=1 && maxLoss<=1);
        }
        free(tight);free(wide);ui_metal_destroy(m);
    }
    CFRelease(regular);CFRelease(medium);
}}
