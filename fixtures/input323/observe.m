// Read-only accessibility query against the freshly launched trial process.
#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>

static id readAX(AXUIElementRef node, CFStringRef attr) {
    CFTypeRef value = NULL;
    if (AXUIElementCopyAttributeValue(node, attr, &value) != kAXErrorSuccess) return nil;
    return CFBridgingRelease(value);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 2) return 2;
        pid_t pid = atoi(argv[1]);
        NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
        for (int i=0; !app && i<40; i++) {
            usleep(25000);
            app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
        }
        if (!app) return 3;
        [app activateWithOptions:0];
        AXUIElementRef client = AXUIElementCreateApplication(pid);
        AXUIElementSetMessagingTimeout(client, 0.15);
        // Ask lazy accessibility adapters for their initial tree before polling focus.
        if (getenv("TREE323")) {
            usleep(250000);
            id window = readAX(client, kAXFocusedWindowAttribute);
            if (window) readAX((__bridge AXUIElementRef)window, kAXChildrenAttribute);
        }
        for (int i=0; i<2; i++) {
            usleep(i ? 1050000 : (getenv("TREE323") ? 250000 : 500000));
            id focus = readAX(client, kAXFocusedUIElementAttribute);
            AXUIElementRef node = (__bridge AXUIElementRef)focus;
            NSString *role = focus ? readAX(node, kAXRoleAttribute) : nil;
            id label = focus ? readAX(node, kAXTitleAttribute) ?: readAX(node, kAXDescriptionAttribute) : nil;
            id value = [role isEqual:@"AXTextField"] ? readAX(node, kAXValueAttribute) : nil;
            printf("REMOTE %.6f %d %s %s [%s]\n", NSProcessInfo.processInfo.systemUptime, app.active,
                   role.UTF8String ?: "-", [label description].UTF8String ?: "-", [value description].UTF8String ?: "-");
            fflush(stdout);
        }
        CFRelease(client);
    }
}
