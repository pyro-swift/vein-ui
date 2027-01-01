// Test builds only. A pipe from the external observer requests native AppKit events.
// No application model access or global mouse input.
#import <Cocoa/Cocoa.h>
#import <mach/mach_vm.h>

static void samplePrivate(void) {
    mach_vm_address_t address = 0;
    mach_vm_size_t size = 0;
    uint64_t pages = 0;
    for (;;) {
        vm_region_top_info_data_t region;
        mach_msg_type_number_t count = VM_REGION_TOP_INFO_COUNT;
        mach_port_t object = MACH_PORT_NULL;
        kern_return_t status = mach_vm_region(mach_task_self(), &address, &size, VM_REGION_TOP_INFO,
                                               (vm_region_info_t)&region, &count, &object);
        if (status == KERN_INVALID_ADDRESS) break;
        if (status != KERN_SUCCESS || !size) return;
        if (object) mach_port_deallocate(mach_task_self(), object);
        pages += region.private_pages_resident;
        address += size;
    }
    fprintf(stderr, "private_resident_bytes %llu\n", pages * vm_page_size);
}

static void layers(CALayer *layer) {
    if (!layer) return;
    if ([layer isKindOfClass:NSClassFromString(@"CAMetalLayer")])
        fprintf(stderr, "CAMetalLayer %s\n", [[[layer valueForKey:@"device"] valueForKey:@"name"] UTF8String]);
    for (CALayer *child in layer.sublayers) layers(child);
}

__attribute__((constructor)) static void installReplay(void) {
    if (!getenv("LIST320_PIPE")) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        char command;
        while (read(STDIN_FILENO, &command, 1) == 1) {
            if (command == 'p') { samplePrivate(); continue; }
            dispatch_async(dispatch_get_main_queue(), ^{
                static NSWindow *owned;
                if (!owned) {
                    owned = NSApp.keyWindow;
                    fprintf(stderr, "scale %.1f maxHz %ld content %.0f %.0f\n", owned.backingScaleFactor,
                            (long)owned.screen.maximumFramesPerSecond,
                            NSWidth(owned.contentView.bounds), NSHeight(owned.contentView.bounds));
                    layers(owned.contentView.layer);
                }
                if (!owned) return;
                if (command == 'h') { [owned orderOut:nil]; return; }
                if (command == 'r') {
                    [owned makeKeyAndOrderFront:nil];
                    [NSApp activateIgnoringOtherApps:YES];
                    return;
                }
                if (command == 'w') [owned setContentSize:NSMakeSize(640, 600)];
                if (command == 'n') [owned setContentSize:NSMakeSize(720, 480)];
                NSView *view = owned.contentView;
                CGFloat top = command == 's' ? 444 : 60;
                NSPoint point = NSMakePoint(160, view.isFlipped ? top : NSHeight(view.bounds) - top);
                point = [view convertPoint:point toView:nil];
                for (int i = 0; i < 2; i++) {
                    NSEvent *event = [NSEvent mouseEventWithType:i ? NSEventTypeLeftMouseUp : NSEventTypeLeftMouseDown
                                                       location:point modifierFlags:0
                                                      timestamp:NSProcessInfo.processInfo.systemUptime
                                                   windowNumber:owned.windowNumber context:nil
                                                    eventNumber:i clickCount:1 pressure:i ? 0 : 1];
                    [NSApp postEvent:event atStart:NO];
                }
            });
        }
    });
}
