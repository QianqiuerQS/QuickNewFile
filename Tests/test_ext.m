#import <Cocoa/Cocoa.h>
#import <FinderSync/FinderSync.h>
#import "../Shared/QNFConfig.h"
#import "../Shared/QNFConstants.h"
#include <assert.h>

@interface FinderSync : FIFinderSync
- (nullable NSMenu *)menuForMenuKind:(FIMenuKind)menuKind;
- (IBAction)handlePromptNewFile:(id)sender;
- (IBAction)handleInstantNewFile:(id)sender;
- (IBAction)handleTemplateNewFile:(id)sender;
@end

@interface FinderSync (TestPrivate)
- (void)dispatchPayload:(NSDictionary *)payloadObj;
@end

// Swizzle/subclass FinderSync in-process to supply deterministic target directory and capture dispatched payloads.
@interface TestableFinderSync : FinderSync
@property (nonatomic, strong) NSURL *stubDirURL;
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *dispatched;
@end

@implementation TestableFinderSync
- (nullable NSURL *)resolveTargetDirectory {
    return self.stubDirURL;
}
- (void)dispatchPayload:(NSDictionary *)payloadObj {
    if (!self.dispatched) {
        self.dispatched = [NSMutableArray array];
    }
    [self.dispatched addObject:payloadObj];
}
@end

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        TestableFinderSync *ext = [[TestableFinderSync alloc] init];
        ext.stubDirURL = [NSURL fileURLWithPath:@"/tmp/qnf_ext_test" isDirectory:YES];

        NSMenu *root = [ext menuForMenuKind:FIMenuKindContextualMenuForContainer];
        assert(root != nil && root.itemArray.count == 1);
        NSMenuItem *top = root.itemArray.firstObject;
        assert([top.title isEqualToString:@"新建文件"]);
        assert(top.submenu != nil && top.submenu.itemArray.count >= 4);

        // Find Markdown item, then construct a brand-new XPC-stripped proxy NSMenuItem (no representedObject, no target).
        NSMenuItem *mdOrig = nil;
        for (NSMenuItem *mi in top.submenu.itemArray) {
            if ([mi.title containsString:@".md"]) {
                mdOrig = mi;
                break;
            }
        }
        assert(mdOrig != nil);
        assert(mdOrig.representedObject == nil);
        assert(mdOrig.target == nil);

        NSMenuItem *xpcProxyItem = [[NSMenuItem alloc] initWithTitle:mdOrig.title action:mdOrig.action keyEquivalent:@""];
        xpcProxyItem.tag = mdOrig.tag;
        // Simulate Finder invoking the selector on the principal object with XPC proxy item.
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [ext performSelector:xpcProxyItem.action withObject:xpcProxyItem];
        #pragma clang diagnostic pop

        assert(ext.dispatched.count == 1);
        NSDictionary *p1 = ext.dispatched[0];
        assert([p1[@"dir"] isEqualToString:@"/tmp/qnf_ext_test"]);
        assert([p1[@"mode"] isEqualToString:@"template"]);
        assert([p1[@"templateId"] isEqualToString:@"md"]);

        // Test prompt item with nil representedObject
        NSMenuItem *promptOrig = top.submenu.itemArray.firstObject;
        NSMenuItem *promptProxy = [[NSMenuItem alloc] initWithTitle:promptOrig.title action:promptOrig.action keyEquivalent:@""];
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [ext performSelector:promptProxy.action withObject:promptProxy];
        #pragma clang diagnostic pop

        assert(ext.dispatched.count == 2);
        NSDictionary *p2 = ext.dispatched[1];
        assert([p2[@"dir"] isEqualToString:@"/tmp/qnf_ext_test"]);
        assert([p2[@"mode"] isEqualToString:@"prompt"]);

        // Test .pptx item callback with XPC-stripped NSMenuItem
        NSMenuItem *pptxOrig = nil;
        for (NSMenuItem *mi in top.submenu.itemArray) {
            if ([mi.title containsString:@".pptx"]) {
                pptxOrig = mi;
                break;
            }
        }
        assert(pptxOrig != nil);
        NSMenuItem *pptxProxy = [[NSMenuItem alloc] initWithTitle:pptxOrig.title action:pptxOrig.action keyEquivalent:@""];
        pptxProxy.tag = pptxOrig.tag;
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [ext performSelector:pptxProxy.action withObject:pptxProxy];
        #pragma clang diagnostic pop
        assert(ext.dispatched.count == 3);
        assert([ext.dispatched[2][@"templateId"] isEqualToString:@"pptx"]);

        printf("FinderSync XPC-stripped menu callback tests passed!\n");
    }
    return 0;
}
