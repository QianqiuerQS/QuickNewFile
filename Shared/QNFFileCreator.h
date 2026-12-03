#import <Foundation/Foundation.h>
#import "QNFConfig.h"

NS_ASSUME_NONNULL_BEGIN

extern NSString *const QNFFileCreatorErrorDomain;

typedef NS_ENUM(NSInteger, QNFFileCreatorErrorCode) {
    QNFFileCreatorErrorInvalidName = 1001,
    QNFFileCreatorErrorAlreadyExists = 1002,
    QNFFileCreatorErrorInvalidDirectory = 1003,
    QNFFileCreatorErrorIOFailed = 1004
};

/// Atomically creates new files from templates or explicit filenames without overwriting existing files.
@interface QNFFileCreator : NSObject

/// Validates a single-component macOS filename (rejects empty, ".", "..", "/", and ":").
+ (BOOL)validateFileName:(NSString *)rawName
             cleanedName:(NSString * _Nullable * _Nullable)cleanedName
                   error:(NSError * _Nullable * _Nullable)error;

/// Returns an unused filename in directoryURL (e.g. "未命名.txt" or "未命名 2.txt") without creating it.
+ (NSString *)suggestedUniqueFileNameWithStem:(NSString *)stem
                                    extension:(nullable NSString *)ext
                                  inDirectory:(NSURL *)directoryURL;

/// Atomically creates a uniquely named file using the template (e.g. "未命名.txt", "未命名 2.txt").
+ (nullable NSURL *)createUniqueFileFromTemplate:(QNFTemplate *)tpl
                                     inDirectory:(NSURL *)directoryURL
                                    templatesDir:(nullable NSURL *)templatesDir
                                           error:(NSError * _Nullable * _Nullable)error;

/// Atomically creates a file with an exact filename; fails with QNFFileCreatorErrorAlreadyExists if it exists.
+ (nullable NSURL *)createFileNamed:(NSString *)fileName
                        inDirectory:(NSURL *)directoryURL
                       withTemplate:(nullable QNFTemplate *)tpl
                       templatesDir:(nullable NSURL *)templatesDir
                              error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
