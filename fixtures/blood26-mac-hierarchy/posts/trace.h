// Prepend only to the disposable fixture's a11y_mac.m. Query the public
// objects synchronously before forwarding the exact arguments to AppKit.
#import <Cocoa/Cocoa.h>
extern void vein_before_post(id target, NSAccessibilityNotificationName name, NSDictionary *info);

static void trace_post(id target, NSAccessibilityNotificationName name) {
    vein_before_post(target, name, nil);
    NSAccessibilityPostNotification(target, name);
}

static void trace_post_info(id target, NSAccessibilityNotificationName name, NSDictionary *info) {
    vein_before_post(target, name, info);
    NSAccessibilityPostNotificationWithUserInfo(target, name, info);
}

#define NSAccessibilityPostNotification trace_post
#define NSAccessibilityPostNotificationWithUserInfo trace_post_info
