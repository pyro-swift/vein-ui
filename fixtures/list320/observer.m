// One owned process per invocation. Never send events to the global event stream.
#import <Cocoa/Cocoa.h>
#import <libproc.h>
#import <mach/mach_time.h>

static NSDictionary *window(pid_t pid) {
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly,
                                                                  kCGNullWindowID));
    for (NSDictionary *win in windows) {
        if ([win[(id)kCGWindowOwnerPID] intValue] == pid && ![win[(id)kCGWindowLayer] intValue] &&
            [win[(id)kCGWindowBounds][@"Width"] intValue] >= 500) return win;
    }
    return nil;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 4 || !CGPreflightScreenCaptureAccess()) return 2;
        pid_t pid = atoi(argv[1]);
        NSData *data = [NSData dataWithContentsOfFile:@(argv[2])];
        NSArray *events = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil][@"events"];
        if (!events.count) return 3;
        for (int j = 0; j < 100 && !window(pid); j++) usleep(50000);
        NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
        [app activateWithOptions:0];
        usleep(400000);
        for (int i = 0; i < 15 && !app.active; i++) {
            [app activateWithOptions:0];
            usleep(100000);
        }
        mach_timebase_info_data_t clock;
        mach_timebase_info(&clock);
        fprintf(stderr, "mach_timebase %u/%u\n", clock.numer, clock.denom);
        NSDictionary *initial = window(pid);
        if (!initial) return 4;
        int chrome = [initial[(id)kCGWindowBounds][@"Height"] intValue] - 480;
        if (chrome < 0 || chrome > 100) return 5;
        double start = NSProcessInfo.processInfo.systemUptime;
        int index = 0;
        for (NSDictionary *event in events) {
            double delay = start + [event[@"ms"] doubleValue] / 1000 - NSProcessInfo.processInfo.systemUptime;
            if (delay > 0) [NSThread sleepForTimeInterval:delay];
            NSString *action = event[@"action"];
            NSDictionary *frame = window(pid)[(id)kCGWindowBounds];
            int width = [event[@"width"] intValue], height = [event[@"height"] intValue];
            struct rusage_info_v2 info = {};
            if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&info)) return 6;
            double elapsed = NSProcessInfo.processInfo.systemUptime - start;
            if (![action isEqual:@"restore"] && (!app.active || !frame)) return 7;
            if (index == 2 || index == 8) {
                if (write(atoi(argv[3]), "p", 1) != 1) return 8;
            }
            char command = 0;
            if ([action isEqual:@"hide"]) command = 'h';
            if ([action isEqual:@"restore"]) command = 'r';
            if ([action isEqual:@"resize"]) command = width == 640 ? 'w' : 'n';
            if ([action isEqual:@"select"]) command = 's';
            if ([action isEqual:@"scroll"] || [action isEqual:@"update"]) command = 'c';
            if (command && write(atoi(argv[3]), &command, 1) != 1) return 8;
            usleep(command == 'h' || command == 'r' ? 550000 : 190000);
            NSDictionary *win = window(pid);
            NSDictionary *bounds = win[(id)kCGWindowBounds];
            printf("%d %s %.6f %llu %llu %llu %d %d %d\n", index, action.UTF8String, elapsed,
                   info.ri_user_time + info.ri_system_time, info.ri_phys_footprint, info.ri_resident_size,
                   [bounds[@"Width"] intValue], [bounds[@"Height"] intValue] - (win ? chrome : 0), app.active);
            fflush(stdout);
            if (![event[@"visible"] boolValue]) {
                if (win) return 9;
            } else {
                if (!win || !app.active || [bounds[@"Width"] intValue] != width ||
                    [bounds[@"Height"] intValue] != height + chrome) return 10;
                NSTask *shot = [NSTask new];
                shot.launchPath = @"/usr/sbin/screencapture";
                shot.arguments = @[@"-x", @"-o", @"-l", [win[(id)kCGWindowNumber] stringValue],
                                   [NSString stringWithFormat:@"%02d.png", index]];
                [shot launch];
                [shot waitUntilExit];
                if (shot.terminationStatus) return 11;
            }
            index++;
        }
    }
}
