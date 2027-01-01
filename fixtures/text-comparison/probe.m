#include "ui_abi.h"
#import <CoreText/CoreText.h>
#import <Foundation/Foundation.h>
#include <assert.h>

static float measure(UiMetal *m, int face, NSString *s, float pt) {
    const uint8_t *bytes = (const uint8_t *)s.UTF8String;
    return ui_metal_measure_text(m, bytes, strlen(s.UTF8String), pt, face, NULL, 0);
}

static void bindFile(UiMetal *m, int face, const char *path) {
    assert(ui_metal_register_face(m, face, (const uint8_t *)path, strlen(path), 0));
}

static NSAttributedString *control(const char *path, NSString *s, float pt, bool tabular) {
    NSURL *url = [NSURL fileURLWithPath:@(path)];
    CFArrayRef faces = CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url);
    assert(faces && CFArrayGetCount(faces) > 0);
    CTFontDescriptorRef desc = CFArrayGetValueAtIndex(faces, 0);
    NSDictionary *attrs = tabular ? @{
        (__bridge id)kCTFontFeatureSettingsAttribute : @[ @{
            (__bridge id)kCTFontOpenTypeFeatureTag : @"tnum",
            (__bridge id)kCTFontOpenTypeFeatureValue : @1
        } ]
    }
                                  : @{};
    CTFontDescriptorRef styled =
        CTFontDescriptorCreateCopyWithAttributes(desc, (__bridge CFDictionaryRef)attrs);
    CTFontRef font = CTFontCreateWithFontDescriptor(styled, pt, NULL);
    NSAttributedString *a = [[NSAttributedString alloc]
        initWithString:s
            attributes:@{(__bridge id)kCTFontAttributeName : (__bridge id)font}];

    CFRelease(font);
    CFRelease(styled);
    CFRelease(faces);
    return a;
}

static void sample(UiMetal *m, int scale, int face, NSString *s, float pt, float width,
                   NSAttributedString *a) {
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)a);
    CTFramesetterRef setter = CTFramesetterCreateWithAttributedString((__bridge CFAttributedStringRef)a);
    CGPathRef box = CGPathCreateWithRect(CGRectMake(0, 0, width, 72), NULL);
    CTFrameRef frame = CTFramesetterCreateFrame(setter, CFRangeMake(0, 0), box, NULL);
    CGPoint origin;
    CTFrameGetLineOrigins(frame, CFRangeMake(0, 1), &origin);
    NSMutableArray *names = [NSMutableArray array];
    for (id item in (__bridge NSArray *)CTLineGetGlyphRuns(line)) {
        CTRunRef run = (__bridge CTRunRef)item;
        CTFontRef f = CFDictionaryGetValue(CTRunGetAttributes(run), kCTFontAttributeName);
        [names addObject:CFBridgingRelease(CTFontCopyPostScriptName(f))];
    }
    if (width == 256 && [s isEqualToString:@"e\u0301x"]) {
        uint64_t stops[] = {0, 3, 4};
        float offsets[3];
        assert(ui_metal_field_offsets(m, (const uint8_t *)s.UTF8String, 4, pt, face, stops, 3, offsets,
                                      3) == 3);
        for (int i = 0; i < 3; i++) {
            CFIndex index = CTLineGetStringIndexForPosition(line, CGPointMake(offsets[i], 0));
            assert(index >= 0 && index <= 3);
            size_t hit = [[s substringToIndex:index] lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
            printf("field\t%d\t%.0f\t%llu\t%zu\t%.5f\n", scale, pt, stops[i], hit, offsets[i]);
        }
    }
    TextRun run = {0};
    run.rect = (blood_f32x4){20, 8, width, 72};
    run.byte_len = strlen(s.UTF8String);
    run.size_milli = pt * 64;
    run.face = face;
    memset(run.rgba, 255, 4);

    assert(ui_metal_render_frame(m, NULL, 0, NULL, 0, NULL, 0, &run, 1, (const uint8_t *)s.UTF8String,
                                 run.byte_len, NULL, 0, NULL, 0, NULL, 0, 0,
                                 UI_METAL_FRAME_OFFSCREEN | UI_METAL_FRAME_NO_GLYPH_BUDGET) > 0);
    int w = 320 * scale, h = 96 * scale, n = w * h * 4;
    uint8_t *pixels = malloc(n);
    assert(pixels && ui_metal_read_pixels(m, pixels, n) == (uint64_t)n);
    int left = w, top = h, right = 0, bottom = 0, count = 0;
    for (int i = 0; i < w * h; i++)
        if (pixels[i * 4 + 3]) {
            left = MIN(left, i % w);
            top = MIN(top, i / w);
            right = MAX(right, i % w + 1);
            bottom = MAX(bottom, i / w + 1);
            count++;
        }
    int bands = 0, last = -100;
    for (int y = 0; y < h; y++)
        for (int x = 0; x < w; x++)
            if (pixels[(y * w + x) * 4 + 3]) {
                if (y - last > 3 * scale)
                    bands++;
                last = y;
                break;
            }
    free(pixels);
    printf("sample\t%s\t%d\t%d\t%.2f\t%.5f\t%.5f\t%.5f\t%.5f\t%d\t%d,%d,%d,%d\t%d\t%s\t%ld\n", s.UTF8String,
           face, scale, pt, width, measure(m, face, s, pt),
           CTLineGetTypographicBounds(line, NULL, NULL, NULL), 72 - origin.y, count, left, top, right,
           bottom, bands, [names componentsJoinedByString:@","].UTF8String,
           CFArrayGetCount(CTFrameGetLines(frame)));
    CFRelease(frame);
    CFRelease(box);
    CFRelease(setter);
    CFRelease(line);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        assert(argc == 3);
        for (int scale = 1; scale <= 2; scale++) {
            UiMetal *m = ui_metal_create(NULL, 320, 96, scale, true);
            assert(m);
            NSString *label = @"Wide mill";
            bindFile(m, 16, argv[1]);
            float before = measure(m, 16, label, 16);
            bindFile(m, 16, argv[2]);
            float after = measure(m, 16, label, 16);
            bindFile(m, 16, argv[1]);
            bindFile(m, 17, argv[2]);
            printf("binding\t%.5f\t%.5f\t%.5f\t%.5f\n", before, after, measure(m, 16, label, 16),
                   measure(m, 17, label, 16));
            bindFile(m, 18, argv[1]);
            assert(ui_metal_set_face_features(m, 18, (const uint8_t *)"tnum", 4));
            for (int pt = 16; pt <= 20; pt += 4) {
                for (NSString *s in @[ label, @"110088", @"e\u0301x", @"A漢" ]) {
                    bool tabular = [s isEqualToString:@"110088"];
                    NSAttributedString *line = control(argv[1], s, pt, tabular);
                    for (NSNumber *width in @[ @64, @64.56793, @65, @256 ])
                        sample(m, scale, tabular ? 18 : 16, s, pt, width.floatValue, line);
                }
            }
            ui_metal_destroy(m);
        }
    }
}
