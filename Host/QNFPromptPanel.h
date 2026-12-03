#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

/// Callback returns nil on success (closing the panel) or a user-facing error message to keep the prompt open.
typedef NSString * _Nullable (^QNFPromptSubmitHandler)(NSString *fileName, BOOL openAfterCreate);

/// Lightweight floating NSPanel used to enter a custom filename when creating a new file from Finder.
@interface QNFPromptPanel : NSObject

+ (void)showForDirectory:(NSURL *)directoryURL
         defaultFileName:(NSString *)defaultFileName
         openAfterCreate:(BOOL)defaultOpen
           submitHandler:(QNFPromptSubmitHandler)submitHandler
           cancelHandler:(nullable dispatch_block_t)cancelHandler;

+ (void)dismissIfVisible;

@end

NS_ASSUME_NONNULL_END
