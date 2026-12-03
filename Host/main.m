#import <Cocoa/Cocoa.h>
#import "QNFAppDelegate.h"

int main(int argc, const char *argv[]) {
    (void)argc;
    (void)argv;
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        QNFAppDelegate *delegate = [[QNFAppDelegate alloc] init];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
