#import "QNFExtensionManager.h"
#import "../Shared/QNFConstants.h"
#import <FinderSync/FinderSync.h>
#include <pwd.h>
#include <unistd.h>

@implementation QNFExtensionManager

+ (BOOL)runToolAtPath:(NSString *)launchPath arguments:(NSArray<NSString *> *)args {
    if (![[NSFileManager defaultManager] isExecutableFileAtPath:launchPath]) {
        return NO;
    }
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:launchPath];
    task.arguments = args;
    task.standardOutput = [NSFileHandle fileHandleWithNullDevice];
    task.standardError = [NSFileHandle fileHandleWithNullDevice];
    NSError *err = nil;
    if (![task launchAndReturnError:&err]) {
        return NO;
    }
    [task waitUntilExit];
    return task.terminationStatus == 0;
}

+ (BOOL)isFinderExtensionEnabled {
    return [FIFinderSyncController isExtensionEnabled];
}

+ (void)ensureExtensionEnabledWithCompletion:(nullable void (^)(BOOL enabled))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *appPath = [NSBundle mainBundle].bundlePath;
        NSString *lsregister = @"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
        if ([appPath hasSuffix:@".app"]) {
            [self runToolAtPath:lsregister arguments:@[@"-f", @"-R", @"-trusted", appPath]];
        }
        [self runToolAtPath:@"/usr/bin/pluginkit" arguments:@[@"-e", @"use", @"-i", kQNFExtBundleID]];

        BOOL enabled = [FIFinderSyncController isExtensionEnabled];
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(enabled);
            });
        }
    });
}

+ (BOOL)setFinderExtensionEnabled:(BOOL)enabled {
    if (enabled) {
        NSString *appPath = [NSBundle mainBundle].bundlePath;
        NSString *lsregister = @"/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
        if ([appPath hasSuffix:@".app"]) {
            [self runToolAtPath:lsregister arguments:@[@"-f", @"-R", @"-trusted", appPath]];
        }
    }
    NSString *election = enabled ? @"use" : @"ignore";
    return [self runToolAtPath:@"/usr/bin/pluginkit" arguments:@[@"-e", election, @"-i", kQNFExtBundleID]];
}

+ (void)openSystemExtensionSettings {
    [FIFinderSyncController showExtensionManagementInterface];
}

+ (NSURL *)launchAgentPlistURL {
    struct passwd *pw = getpwuid(getuid());
    NSString *realHome = pw && pw->pw_dir ? [NSString stringWithUTF8String:pw->pw_dir] : NSHomeDirectory();
    NSString *dir = [realHome stringByAppendingPathComponent:@"Library/LaunchAgents"];
    return [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.plist", kQNFLaunchAgentLabel]]];
}

+ (BOOL)isLaunchAtLoginEnabled {
    return [[NSFileManager defaultManager] fileExistsAtPath:[self launchAgentPlistURL].path];
}

+ (BOOL)setLaunchAtLoginEnabled:(BOOL)enabled error:(NSError **)error {
    NSURL *plistURL = [self launchAgentPlistURL];
    NSFileManager *fm = [NSFileManager defaultManager];

    if (!enabled) {
        if ([fm fileExistsAtPath:plistURL.path]) {
            return [fm removeItemAtURL:plistURL error:error];
        }
        return YES;
    }

    NSURL *agentsDir = [plistURL URLByDeletingLastPathComponent];
    if (![fm createDirectoryAtURL:agentsDir withIntermediateDirectories:YES attributes:nil error:error]) {
        return NO;
    }

    NSString *bundlePath = [NSBundle mainBundle].bundlePath;
    NSArray<NSString *> *programArgs = [bundlePath hasSuffix:@".app"]
        ? @[@"/usr/bin/open", @"-a", bundlePath]
        : @[[NSBundle mainBundle].executablePath ?: bundlePath];

    NSDictionary *plist = @{
        @"Label": kQNFLaunchAgentLabel,
        @"ProgramArguments": programArgs,
        @"RunAtLoad": @YES
    };
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:plist
                                                              format:NSPropertyListXMLFormat_v1_0
                                                             options:0
                                                               error:error];
    if (!data) {
        return NO;
    }
    return [data writeToURL:plistURL options:NSDataWritingAtomic error:error];
}

@end
