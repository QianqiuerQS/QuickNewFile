#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Manages Finder Sync extension registration/enablement and LaunchAgent auto-start.
@interface QNFExtensionManager : NSObject

/// Returns YES if macOS reports the Finder Sync extension as enabled.
+ (BOOL)isFinderExtensionEnabled;

/// Registers the host app bundle with LaunchServices and enables the Finder Sync extension asynchronously.
+ (void)ensureExtensionEnabledWithCompletion:(nullable void (^)(BOOL enabled))completion;

/// Enables or disables the Finder Sync extension synchronously (used when enabling from UI or quitting).
+ (BOOL)setFinderExtensionEnabled:(BOOL)enabled;

/// Opens macOS System Settings extension management UI.
+ (void)openSystemExtensionSettings;

/// Returns YES if the user LaunchAgent plist is currently installed.
+ (BOOL)isLaunchAtLoginEnabled;

/// Installs or removes the LaunchAgent plist for automatic startup on login.
+ (BOOL)setLaunchAtLoginEnabled:(BOOL)enabled error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
