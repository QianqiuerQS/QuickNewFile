#import <Cocoa/Cocoa.h>
#import "../Shared/QNFConfig.h"

NS_ASSUME_NONNULL_BEGIN

@protocol QNFSettingsWindowDelegate <NSObject>
- (void)settingsDidUpdateConfig:(QNFConfig *)config;
- (void)settingsWindowDidClose;
@end

/// Lazy-allocated AppKit preferences and template manager window.
@interface QNFSettingsWindow : NSObject

+ (void)showWithConfig:(QNFConfig *)config delegate:(id<QNFSettingsWindowDelegate>)delegate;
+ (void)closeIfVisible;

@end

NS_ASSUME_NONNULL_END
