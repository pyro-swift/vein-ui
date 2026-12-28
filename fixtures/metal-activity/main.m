#import <Cocoa/Cocoa.h>
#import <CoreText/CoreText.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#include <assert.h>
#include <libproc.h>

enum { W = 1920, H = 1360, R = 16, N = 64, L = 20 };
typedef struct {
  int value[N];
} Frame;
typedef struct {
  unsigned x, y, glyph, color;
} Item;
static id<MTLDevice> dev;
static id<MTLCommandQueue> queue;
static id<MTLRenderPipelineState> pipeState;
static id<MTLTexture> atlas, cache;
static id<MTLBuffer> items, bindings;
static id<MTLIndirectCommandBuffer> retained;
static bool useRetained;
static CAMetalLayer *layer;
static Frame trace[13], last;
static const int xs[] = {48, 760, 1140, 1560};
static int base;
static NSString *shader =
    @"#include <metal_stdlib>\n"
     "using namespace metal; struct V{float4 p[[position]];float2 uv;float4 "
     "ink;};"
     "vertex V vertexMain(uint i[[vertex_id]],uint n[[instance_id]],device "
     "const uint4 *buf[[buffer(0)]]){"
     "uint4 a=buf[n];float2 u=float2(i&1,i>>1);"
     "float2 size=a.z==0?float2(1920,72):float2(20,40);"
     "float2 p=(float2(a.xy)+u*size)/float2(1920,1360);"
     "return {float4(p.x*2-1,1-p.y*2,0,1),float2(a.z*20+u.x*20,u.y*40),"
     "a.z==0?(a.w==0?float4(.10,.14,.20,1):float4(.06,.08,.12,1)):float4(.85,."
     "92,1,1)};}"
     "struct Glyphs { texture2d<float> tex [[id(0)]]; };"
     "fragment float4 fragmentMain(V in[[stage_in]],constant Glyphs& "
     "g[[buffer(0)]]){"
     "constexpr sampler s(coord::pixel,filter::nearest);return "
     "in.ink*g.tex.sample(s,in.uv).r;}";
static id<MTLTexture> target(void) {
  MTLTextureDescriptor *d = [MTLTextureDescriptor
      texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                   width:W
                                  height:H
                               mipmapped:NO];
  d.storageMode = MTLStorageModePrivate;
  d.usage = MTLTextureUsageRenderTarget;
  return [dev newTextureWithDescriptor:d];
}
static void setup(void) {
  dev = MTLCreateSystemDefaultDevice();
  assert(dev);
  queue = [dev newCommandQueue];
  NSError *err = nil;
  id<MTLLibrary> lib = [dev newLibraryWithSource:shader options:nil error:&err];
  if (!lib) {
    NSLog(@"%@", err);
    abort();
  }
  MTLRenderPipelineDescriptor *p = [MTLRenderPipelineDescriptor new];
  p.vertexFunction = [lib newFunctionWithName:@"vertexMain"];
  p.fragmentFunction = [lib newFunctionWithName:@"fragmentMain"];
  MTLRenderPipelineColorAttachmentDescriptor *a = p.colorAttachments[0];
  a.pixelFormat = MTLPixelFormatBGRA8Unorm;
  a.blendingEnabled = YES;
  a.sourceRGBBlendFactor = a.sourceAlphaBlendFactor = MTLBlendFactorOne;
  a.destinationRGBBlendFactor = a.destinationAlphaBlendFactor =
      MTLBlendFactorOneMinusSourceAlpha;
  p.supportIndirectCommandBuffers = YES;
  pipeState = [dev newRenderPipelineStateWithDescriptor:p error:&err];
  if (!pipeState) {
    NSLog(@"%@", err);
    abort();
  }
  uint8_t pixels[2560 * 40] = {0};
  CGContextRef c = CGBitmapContextCreate(pixels, 2560, 40, 8, 2560, NULL,
                                         (CGBitmapInfo)kCGImageAlphaOnly);
  CTFontRef font = CTFontCreateWithName(CFSTR("Menlo"), 28, NULL);
  CGContextSetGrayFillColor(c, 1, 1);
  CGContextFillRect(c, CGRectMake(0, 0, 20, 40));
  for (unsigned short ch = 32; ch < 127; ch++) {
    CGGlyph g;
    assert(CTFontGetGlyphsForCharacters(font, &ch, &g, 1));
    CGPoint pt = {ch * 20 + 1, 10};
    CTFontDrawGlyphs(font, &g, &pt, 1, c);
  }
  CFRelease(font);
  CGContextRelease(c);
  atlas = [dev newTextureWithDescriptor:
                   [MTLTextureDescriptor
                       texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm
                                                    width:2560
                                                   height:40
                                                mipmapped:NO]];
  [atlas replaceRegion:MTLRegionMake2D(0, 0, 2560, 40)
           mipmapLevel:0
             withBytes:pixels
           bytesPerRow:2560];
  id<MTLArgumentEncoder> args =
      [p.fragmentFunction newArgumentEncoderWithBufferIndex:0];
  bindings = [dev newBufferWithLength:args.encodedLength
                              options:MTLResourceStorageModeShared];
  [args setArgumentBuffer:bindings offset:0];
  [args setTexture:atlas atIndex:0];
  items = [dev newBufferWithLength:sizeof(Item) * (N + 8) * L
                           options:MTLResourceStorageModeShared];
  MTLIndirectCommandBufferDescriptor *desc =
      [MTLIndirectCommandBufferDescriptor new];
  desc.commandTypes = MTLIndirectCommandTypeDraw;
  desc.inheritBuffers = YES;
  desc.inheritPipelineState = YES;
  retained = [dev newIndirectCommandBufferWithDescriptor:desc
                                         maxCommandCount:1
                                                 options:0];
  assert(retained);
  [[retained indirectRenderCommandAtIndex:0]
      drawPrimitives:MTLPrimitiveTypeTriangleStrip
         vertexStart:0
         vertexCount:4
       instanceCount:R + 4 * L + N * L
        baseInstance:0];
  for (id<MTLCounterSet> set in dev.counterSets)
    for (id<MTLCounter> counter in set.counters)
      fprintf(stderr, "%s ", counter.name.UTF8String);
  fprintf(stderr, "\n");
  layer = [CAMetalLayer layer];
  layer.device = dev;
  layer.pixelFormat = a.pixelFormat;
  layer.framebufferOnly = NO;
  layer.contentsScale = 2;
  layer.drawableSize = CGSizeMake(W, H);
}
static void label(Item *out, int x, int y, const char *s) {
  for (int i = 0; i < L; i++)
    out[i] = (Item){x + 20 * i, y, *s ? *s++ : 32, 0};
}
static void header(void) {
  Item *b = items.contents;
  base = 0;
  for (int j = 0; j < R; j++)
    b[base++] = (Item){0, 144 + j * 72, 0, j % 2};
  const char *names[] = {"Process", "ID", "CPU %", "Memory MiB"};
  for (int j = 0; j < 4; j++) {
    label(b + base, xs[j], 60, names[j]);
    base += L;
  }
}
static void cell(int i, int v) {
  char s[40];
  int col = i / R;
  if (col == 0)
    snprintf(s, sizeof s, "Process %03d", v);
  else if (col == 2)
    snprintf(s, sizeof s, "%d.%d", v / 10, v % 10);
  else
    snprintf(s, sizeof s, "%d", v);
  label((Item *)items.contents + base + i * L, xs[col], 160 + i % R * 72, s);
}
static void render(id<MTLCommandBuffer> cb, id<MTLTexture> dst, int start,
                   int end, bool load, MTLScissorRect rect) {
  MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
  MTLRenderPassColorAttachmentDescriptor *a = rp.colorAttachments[0];
  a.texture = dst;
  a.loadAction = load ? MTLLoadActionLoad : MTLLoadActionClear;
  a.clearColor = MTLClearColorMake(.06, .08, .12, 1);
  a.storeAction = MTLStoreActionStore;
  id<MTLRenderCommandEncoder> e = [cb renderCommandEncoderWithDescriptor:rp];
  [e setRenderPipelineState:pipeState];
  [e setScissorRect:rect];
  [e setVertexBuffer:items offset:start * sizeof(Item) atIndex:0];
  [e setFragmentBuffer:bindings offset:0 atIndex:0];
  [e useResource:atlas
           usage:MTLResourceUsageRead
          stages:MTLRenderStageFragment];
  if (useRetained)
    [e executeCommandsInBuffer:retained withRange:NSMakeRange(0, 1)];
  else
    [e drawPrimitives:MTLPrimitiveTypeTriangleStrip
          vertexStart:0
          vertexCount:4
        instanceCount:end - start];
  [e endEncoding];
}
static void copyImage(id<MTLCommandBuffer> cb, id<MTLTexture> src,
                      id<MTLTexture> dst) {
  id<MTLBlitCommandEncoder> e = [cb blitCommandEncoder];
  [e copyFromTexture:src toTexture:dst];
  [e endEncoding];
}
static void frame(char mode, Frame f, bool initial, int scenario, int rep,
                  int tick, id<MTLBuffer> readback) {
  useRetained = mode == 'B';
  double t = CACurrentMediaTime();
  uint64_t before = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID);
  int changes = 0, x = W, y = H, right = 0, bottom = 0;
  bool identity = initial;

  for (int i = 0; i < N; i++) {
    bool dirty = initial || last.value[i] != f.value[i];

    if (!dirty)
      continue;
    changes++;
    if (i < 2 * R)
      identity = true;
    int cx = xs[i / R], cy = 160 + i % R * 72;
    x = MIN(x, cx);
    y = MIN(y, cy);
    right = MAX(right, MIN(cx + 400, W));
    bottom = MAX(bottom, cy + 40);
  }
  if (!changes) {
    if (!readback)
      printf("%c,%d,%d,%d,0,0,0,0,0,0,0,%lu,0,0,0\n", mode, scenario, rep, tick,
             cache.allocatedSize);
    return;
  }
  if (initial || mode == 'A')
    header();
  for (int i = 0; i < N; i++)
    if (initial || mode == 'A' || last.value[i] != f.value[i])
      cell(i, f.value[i]);
  last = f;
  id<CAMetalDrawable> d = readback ? nil : layer.nextDrawable;
  id<MTLTexture> dst = readback ? target() : d.texture;
  assert(dst && dst.width == W && dst.height == H);
  id<MTLCommandBuffer> cb = [queue commandBuffer];
  MTLScissorRect full = {0, 0, W, H};
  int end = base + N * L, split = base + 2 * R * L;
  if (mode == 'C') {
    MTLScissorRect box = {x, y, right - x, bottom - y};
    // Repaint the background in the same pass before replaying text.
    render(cb, cache, 0, end, !initial, initial ? full : box);
    copyImage(cb, cache, dst);
  } else if (mode == 'D') {
    if (identity)
      render(cb, cache, 0, split, false, full);
    copyImage(cb, cache, dst);
    render(cb, dst, split, end, true, full);
  } else
    render(cb, dst, 0, end, false, full);
  if (readback) {
    id<MTLBlitCommandEncoder> e = [cb blitCommandEncoder];
    [e copyFromTexture:dst
                     sourceSlice:0
                     sourceLevel:0
                    sourceOrigin:MTLOriginMake(0, 0, 0)
                      sourceSize:MTLSizeMake(W, H, 1)
                        toBuffer:readback
               destinationOffset:0
          destinationBytesPerRow:W * 4
        destinationBytesPerImage:W * H * 4];
    [e endEncoding];
  } else {
    [d addPresentedHandler:^(id<MTLDrawable> drawable) {
      if (!initial)
        fprintf(stderr, "display %c %d %d %d %.2f\n", mode, rep, scenario, tick,
                drawable.presentedTime > 0 ? (drawable.presentedTime - t) * 1e6
                                           : -1);
    }];
    [cb presentDrawable:d];
  }
  [cb commit];
  double submitted = CACurrentMediaTime();
  [cb waitUntilCompleted];
  assert(cb.status == MTLCommandBufferStatusCompleted);
  if (readback || initial)
    return;
  double done = CACurrentMediaTime();
  uint64_t elapsedCPU =
      clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) - before;
  struct rusage_info_v2 u = {0};
  assert(!proc_pid_rusage(getpid(), RUSAGE_INFO_V2, (rusage_info_t *)&u));
  printf("%c,%d,%d,%d,%d,%.2f,%.2f,%.2f,%.2f,%llu,%llu,%lu,%d,%d,%.6f\n", mode,
         scenario, rep, tick, changes, (submitted - t) * 1e6,
         (cb.GPUEndTime - cb.GPUStartTime) * 1e6, (done - t) * 1e6,
         elapsedCPU / 1e3, u.ri_resident_size, u.ri_phys_footprint,
         cache.allocatedSize, mode == 'C' || mode == 'D' ? W * H * 4 : 0,
         identity, done);
}
static Frame input(int scenario, int tick) {
  if (scenario < 0)
    return trace[tick];
  Frame f = trace[0];
  for (int i = 0; i < scenario; i++)
    f.value[(i < 32 ? 32 : 0) + (i * 13) % 32] += tick;
  return f;
}
static void pump(double deadline) {
  do {
    NSEvent *ev = [NSApp
        nextEventMatchingMask:NSEventMaskAny
                    untilDate:[NSDate
                                  dateWithTimeIntervalSinceNow:
                                      MAX(0, deadline - CACurrentMediaTime())]
                       inMode:NSDefaultRunLoopMode
                      dequeue:YES];
    if (ev)
      [NSApp sendEvent:ev];
  } while (CACurrentMediaTime() < deadline);
}
static void begin(char m) { cache = (m == 'C' || m == 'D') ? target() : nil; }
int main(void) {
  @autoreleasepool {
    for (int j = 0; j <= 12; j++)
      for (int i = 0; i < R; i++) {
        int id, cpuValue, memory;
        assert(scanf("%d%d%d", &id, &cpuValue, &memory) == 3);
        trace[j].value[i] = trace[j].value[R + i] = id;
        trace[j].value[2 * R + i] = cpuValue;
        trace[j].value[3 * R + i] = memory;
      }
    [NSApplication sharedApplication];
    [NSApp finishLaunching];
    setup();
    fprintf(stderr, "%s\n", dev.name.UTF8String);
    int cases[] = {-1, 0, 1, 6, 32, 64};
    for (int k = 0; k < 6; k++)
      @autoreleasepool {
        id<MTLBuffer> ref =
            [dev newBufferWithLength:W * H * 4
                             options:MTLResourceStorageModeShared];
        id<MTLBuffer> check =
            [dev newBufferWithLength:W * H * 4
                             options:MTLResourceStorageModeShared];
        for (char m = 'B'; m <= 'D'; m++) {
          begin(m);
          Frame prev = {0};
          for (int j = 0; j <= 12; j++)
            @autoreleasepool {
              Frame f = input(cases[k], j);
              Item saved[(N + 8) * L];
              memcpy(saved, items.contents, sizeof saved);
              frame('A', f, true, 0, 0, 0, ref);
              memcpy(items.contents, saved, sizeof saved);
              last = prev;
              frame(m, f, j == 0, 0, 0, 0, check);
              assert(!memcmp(ref.contents, check.contents, W * H * 4));
              prev = f;
            }
        }
      }
    fprintf(stderr, "parity OK\n");
    NSWindow *win =
        [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 960, 680)
                                    styleMask:NSWindowStyleMaskTitled
                                      backing:NSBackingStoreBuffered
                                        defer:NO];
    win.title = @"Metal Activity replay";
    win.releasedWhenClosed = NO;
    win.contentView.layer = layer;
    win.contentView.wantsLayer = YES;
    [win center];
    [win orderFrontRegardless];
    pump(CACurrentMediaTime() + 0.25);
    puts("mode,cells,rep,tick,changed,submit_us,gpu_us,done_us,cpu_us,rss,"
         "footprint,cache,blit_bytes,identity,done_time");
    fflush(stdout);
    bool witness = getenv("VEIN_DISPLAY_CHECK") != NULL;
    for (int rep = 0; rep < (witness ? 1 : 3); rep++)
      for (int j = 0; j < 4; j++)
        @autoreleasepool {
          char m = 'A' + (j + rep) % 4;
          begin(m);
          if (witness) {
            [win orderFrontRegardless];
            pump(CACurrentMediaTime() + .2);
            fprintf(stderr, "visible %c %d\n", m,
                    !!(win.occlusionState & NSWindowOcclusionStateVisible));
          }
          for (int k = 0; k < (witness ? 1 : 6); k++)
            @autoreleasepool {
              int scenario = cases[k];
              frame(m, input(scenario, 0), true, 0, 0, 0, nil);
              pump(CACurrentMediaTime() + .10);
              struct rusage_info_v6 u = {0}, v = {0};
              assert(!proc_pid_rusage(getpid(), RUSAGE_INFO_V6,
                                      (rusage_info_t *)&u));
              double start = CACurrentMediaTime();
              for (int i = 1; i <= 12; i++)
                @autoreleasepool {
                  pump(start + i * (scenario < 0 ? 1.0 : 1.0 / 60));
                  frame(m, input(scenario, i), false, scenario, rep, i, nil);
                }
              assert(!proc_pid_rusage(getpid(), RUSAGE_INFO_V6,
                                      (rusage_info_t *)&v));
              fprintf(stderr, "energy %c %d %d %llu %.4f\n", m, rep, scenario,
                      v.ri_energy_nj - u.ri_energy_nj,
                      CACurrentMediaTime() - start);
              fflush(stdout);
            }
        }
    pump(CACurrentMediaTime() + .25);
    [win close];
  }
}
