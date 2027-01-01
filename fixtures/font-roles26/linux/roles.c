// Test-only access to the independent measurement cache.
#include "wgpu_linux.c"
#include FT_MULTIPLE_MASTERS_H
#include FT_TRUETYPE_TABLES_H
#include <assert.h>

extern unsigned paint_missing(UiText *, uint8_t, const uint8_t *, unsigned);
extern FT_Face paint_face(UiText *, uint8_t, uint16_t);

static int weight_of(FT_Face f) {
    assert(f);
    if (!FT_HAS_MULTIPLE_MASTERS(f)) {
        TT_OS2 *os = FT_Get_Sfnt_Table(f, ft_sfnt_os2);
        assert(os && os->version != 0xffff);
        return os->usWeightClass;
    }
    FT_MM_Var *axes = NULL;
    FT_Fixed coord[16];
    assert(!FT_Get_MM_Var(f, &axes) && axes && axes->num_axis <= 16);
    assert(!FT_Get_Var_Design_Coordinates(f, axes->num_axis, coord));
    int actual = 0;
    for (FT_UInt i = 0; i < axes->num_axis; ++i) {
        if (axes->axis[i].tag == FT_MAKE_TAG('w','g','h','t')) actual = (int)(coord[i] >> 16);
        if (axes->axis[i].tag == FT_MAKE_TAG('w','d','t','h')) assert(coord[i] == 100*65536);
    }
    FT_Done_MM_Var(f->glyph->library, axes);
    assert(actual);
    return actual;
}

static int measured_weight(UiText *t, uint8_t slot, float pt, float scale) {
    pthread_mutex_lock(&g_measure_mu);
    const MeasureRegFace *reg = ui_measure_find_reg_locked(t,slot);
    assert(reg);
    MeasureSizedFont *f = ui_measure_get_sized_locked(&reg->file,ui_linux_px_q4(ui_linux_size_milli(pt),scale));
    assert(f);
    int actual = weight_of(f->ft);
    pthread_mutex_unlock(&g_measure_mu);
    return actual;
}

static void bind_file(UiGpu *gpu, uint8_t slot, const char *path, unsigned axis) {
    assert(ui_gpu_register_face(gpu,slot,(const uint8_t *)path,strlen(path),axis));
}

int main(int argc, char **argv) {
    assert(argc == 2);
    bool stock = strcmp(argv[1],"stock")==0;
    assert(stock || strcmp(argv[1],"candidate")==0);
    const char *paths[] = {"./Figtree.ttf","./InstrumentSans.ttf","./IBMPlexMono-Regular.ttf"};
    const uint8_t label[] = "MmmmW 42 ms";
    unsigned mismatches=0;
    puts("profile\tdensity\tfile\trequested\tmeasure\tpaint\tpt\tadvance\tink");
    for (unsigned d=0;d<3;++d) {
        float scale=(float[]){1,1.25,2}[d];
        UiGpu *gpu=ui_gpu_create(NULL,320,80,scale);
        assert(gpu);
        UiText *t=ui_gpu_text(gpu);
        size_t bytes=(size_t)(320*scale)*(size_t)(80*scale)*4;
        uint8_t *pixels=malloc(bytes), *initial=malloc(bytes);
        assert(t && pixels && initial);
        for (unsigned family=0;family<3;++family) {
            for (unsigned w=0;w<(family==2?1u:4u);++w) bind_file(gpu,16+w,paths[family],w);
            const char *samples[]={"中文","שלום","👩‍💻","é","MmmmW","\xf4\x8f\xbf\xbf"};
            for (unsigned i=0;i<6;++i) {
                const uint8_t *s=(const uint8_t *)samples[i];
                unsigned len=strlen(samples[i]);
                unsigned missing=paint_missing(t,16,s,len);
                float width=ui_text_measure(t,scale,s,len,18,16,NULL,0);
                fprintf(stderr,"family=%u density=%.2f sample=%u missing=%u width=%.4f\n",
                        family,scale,i,missing,width);
                if (i==5) assert(missing);
                assert(!stock && missing ? width==0 : width>0);
            }
            for (unsigned j=0;j<8;++j) {
                float pt=(float[]){12,13,22,28}[j%4]*(j<4?1:1.25f);
                for (unsigned w=0;w<(family==2?1u:4u);++w) {
                    uint8_t slot=16+w;
                    float width=ui_text_measure(t,scale,label,sizeof(label)-1,pt,slot,NULL,0);
                    float fm[4];
                    assert(isfinite(width) && width>0 && width<300 && ui_text_font_metrics(t,pt,slot,fm));
                    int measurement=measured_weight(t,slot,pt,scale);
                    FT_Face face=paint_face(t,slot,ui_linux_size_milli(pt));
                    int paint=weight_of(face);
                    int expected=400+100*(int)w;
                    int original=family==0?300:400;
                    assert(measurement==(stock?original:expected) && paint==measurement);
                    if (paint!=expected || measurement!=expected) ++mismatches;
                    assert(fm[0]>0 && fm[1]>=0 && fm[2]>=0);
                    TextRun run={0};
                    run.rect=(blood_f32x4){8,8,width,pt*1.75f};
                    run.byte_len=sizeof(label)-1;
                    run.size_milli=ui_linux_size_milli(pt);
                    run.face=slot;
                    memset(run.rgba,255,4);
                    assert(ui_gpu_render(gpu,NULL,0,&run,1,label,run.byte_len,NULL,0,NULL,0,NULL,0,0));
                    assert(ui_gpu_read_pixels(gpu,pixels,bytes)==bytes);
                    unsigned ink=0;
                    for (size_t k=0;k<bytes;k+=4) if (pixels[k]>128) ++ink;
                    assert(ink>10 && ink<bytes/16);
                    if (!w) memcpy(initial,pixels,bytes);
                    else if (!stock && w==3) assert(memcmp(initial,pixels,bytes)!=0);
                    printf("%s\t%.2f\t%s\t%d\t%d\t%d\t%.2f\t%.5f\t%u\n",
                        argv[1],scale,face->family_name,expected,measurement,paint,pt,width,ink);
                }
            }
        }
        if (!stock) {
            // Reset on an unsupported static weight, out-of-range variable
            // weight, malformed spec or full measurement registry.
            for (unsigned bad=0;bad<4;++bad) {
                bind_file(gpu,16,paths[0],3);
                assert(measured_weight(t,16,18,scale)==700 && weight_of(paint_face(t,16,18*64))==700);
                const char *file=bad==0?paths[2]:paths[0];
                if (bad==3) {
                    // Fill remaining registry entries in this isolated, single-threaded test.
                    for (unsigned i=0;i<MEASURE_REG_CAP;++i) {
                        if (!g_measure.reg_faces[i].used) g_measure.reg_faces[i].used=true;
                    }
                }
                uint8_t slot=bad==3?20:16;
                assert(!ui_gpu_register_face(gpu,slot,(const uint8_t*)file,bad==2?0:strlen(file),bad==1?4:3));
                assert(!ui_measure_find_reg_locked(t,slot));
                assert(paint_face(t,slot,18*64)==paint_face(t,0,18*64));
                if (bad==3) {
                    for (unsigned i=0;i<MEASURE_REG_CAP;++i) {
                        if (!g_measure.reg_faces[i].owner) g_measure.reg_faces[i].used=false;
                    }
                }
            }
        }
        free(initial); free(pixels); ui_gpu_destroy(gpu);
    }
    fprintf(stderr,"%s mismatches=%u\n",argv[1],mismatches);
    return stock ? (mismatches==168?0:1) : (mismatches?1:0);
}
