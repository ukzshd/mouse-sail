// macOS 27 Dock gestures. Adapted from Mac Mouse Fix 2.2.6, see NOTICE.md.
#import <Cocoa/Cocoa.h>
#import <dlfcn.h>
#import "Bridge.h"

// Only the selectors MouseSail uses. No private SDK headers are required.
@interface HIDEvent : NSObject
- (instancetype)initWithType:(uint32_t)type timestamp:(uint64_t)time senderID:(uint64_t)sender;
- (void)setOptions:(uint32_t)flags;
- (void)setIntegerValue:(NSInteger)value forField:(uint32_t)field;
- (void)setDoubleValue:(double)value forField:(uint32_t)field;
- (void)appendEvent:(HIDEvent *)event;
@end

enum {
    Velocity = 9, DockSwipe = 23, PhaseShift = 24,
    VelocityX = Velocity << 16, VelocityY, VelocityZ,
    Motion = (DockSwipe << 16) + 1, Progress, Flavor = (DockSwipe << 16) + 5,
    Primary = 3, Begin = 1, Change = 2, End = 4, Cancel = 8
};
static void (*attach)(CGEventRef, CFTypeRef);
static CFTypeRef (*copyHID)(CGEventRef);
static Class hidClass;

int dockReady(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (@available(macOS 27.0, *)) {
            void *sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
            if (sky) attach = dlsym(sky, "SLEventSetIOHIDEvent");
            copyHID = dlsym(RTLD_DEFAULT, "CGEventCopyIOHIDEvent");
            hidClass = NSClassFromString(@"HIDEvent");
            for (NSString *method in @[@"initWithType:timestamp:senderID:", @"setOptions:",
                     @"setIntegerValue:forField:", @"setDoubleValue:forField:", @"appendEvent:"]) {
                if (![hidClass instancesRespondToSelector:NSSelectorFromString(method)]) hidClass = Nil;
            }
        }
    });
    return attach && hidClass;
}

// Returns a retained event. Building and posting are separate so tests never move the desktop.
static CGEventRef makeSwipe(int axis, int phase, double progress, double speed) {
    if (!dockReady()) return NULL;
    HIDEvent *swipe = [[hidClass alloc] initWithType:DockSwipe timestamp:0 senderID:0];
    if (!swipe) return NULL;
    [swipe setOptions:(uint32_t)phase << PhaseShift];
    [swipe setIntegerValue:axis forField:Motion];
    [swipe setIntegerValue:Primary forField:Flavor];
    [swipe setDoubleValue:-progress forField:Progress];
    if (phase == End || phase == Cancel) {
        HIDEvent *velocity = [[hidClass alloc] initWithType:Velocity timestamp:0 senderID:0];
        if (!velocity) return NULL;
        [velocity setDoubleValue:speed forField:VelocityX];
        [velocity setDoubleValue:speed forField:VelocityY];
        [velocity setDoubleValue:0 forField:VelocityZ];
        [swipe appendEvent:velocity];
    }
    CGEventRef event = CGEventCreate(NULL);
    if (event) {
        CGEventSetType(event, 30);
        attach(event, (__bridge CFTypeRef)swipe);
    }
    return event;
}

int checkBridge(void) {
    if (!dockReady() || !copyHID) return 0;
    for (int axis = 1; axis <= 2; ++axis) {
        for (int phase = Begin; phase <= Cancel; phase <<= 1) {
            CGEventRef event = makeSwipe(axis, phase, 0.25, 0.4);
            if (!event) return 0;
            CFTypeRef payload = copyHID(event);
            CFRelease(event);
            if (!payload) return 0;
            CFRelease(payload);
        }
    }
    return 1;
}

void dockGesture(double delta, int axis, int phase) {
    // The main run loop handles a single gesture at a time. Retain the last
    // nonzero movement for the delayed end retry and cancel on reversal.
    static double position, last;
    if (phase == Begin) position = 0;
    if (phase == Begin || phase == Change) {
        if (delta == 0 && phase == Change) return;
        position += delta;
        last = delta;
    } else if (phase == End && (position == 0 || last * position < 0)) {
        phase = Cancel;
    }
    CGEventRef event = makeSwipe(axis, phase, position, last * 100);
    if (!event) return;
    CGEventPost(kCGSessionEventTap, event);
    CFRelease(event);
}

// Companion event for apps that use gesture tracking in addition to pixel scrolling.
// Adapted from Mac Mouse Fix 2.2.6 GestureScrollSimulator.m.
void scrollGesture(double x, double y, int phase) {
    CGEventRef e = CGEventCreate(NULL);
    CGEventSetType(e, 29);
    CGEventSetIntegerValueField(e, 110, 6);
    CGEventSetDoubleValueField(e, 116, x);
    CGEventSetDoubleValueField(e, 119, y);
    CGEventSetIntegerValueField(e, 132, phase);
    CGEventPost(kCGHIDEventTap, e);
    CFRelease(e);
}
