#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, QNFMenuMode) {
    QNFMenuModeSubmenu = 0, // Right-click shows "新建文件 ▸" submenu
    QNFMenuModePrompt = 1,  // Right-click opens filename prompt directly
    QNFMenuModeInstant = 2  // Right-click immediately creates default template
};

/// Represents a file template shown in the Finder context menu.
@interface QNFTemplate : NSObject <NSCopying>

@property (nonatomic, copy) NSString *templateId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *ext;
@property (nonatomic, copy) NSString *defaultStem;
@property (nonatomic, copy) NSString *content;
@property (nonatomic, copy, nullable) NSString *templateFileName;
@property (nonatomic, assign) BOOL executable;
@property (nonatomic, assign) BOOL enabled;

- (instancetype)initWithDictionary:(NSDictionary *)dict;
- (NSDictionary *)toDictionary;
- (NSString *)displayLabel;

@end

/// Shared configuration loaded by both the Menu Bar host app and the Finder Sync extension.
@interface QNFConfig : NSObject

@property (nonatomic, assign) NSInteger schemaVersion;
@property (nonatomic, assign) BOOL didMigrate;
@property (nonatomic, assign) QNFMenuMode menuMode;
@property (nonatomic, copy) NSString *defaultTemplateId;
@property (nonatomic, assign) BOOL promptForName;
@property (nonatomic, assign) BOOL revealInFinder;
@property (nonatomic, assign) BOOL openAfterCreate;
@property (nonatomic, assign) BOOL disableExtensionOnQuit;
@property (nonatomic, strong) NSMutableArray<QNFTemplate *> *templates;

/// Returns the shared container directory URL used to store config.json and custom templates.
+ (NSURL *)sharedContainerDirectoryURL;

/// Returns the templates subdirectory URL inside a container directory.
+ (NSURL *)templatesDirectoryURLInContainer:(NSURL *)containerURL;

/// Returns the config.json URL inside a container directory.
+ (NSURL *)configFileURLInContainer:(NSURL *)containerURL;

/// Returns the config file modification timestamp (nanoseconds) or 0 if unavailable.
+ (uint64_t)configModificationStampInContainer:(NSURL *)containerURL;

/// Returns the default configuration with built-in templates.
+ (instancetype)defaultConfig;

/// Loads config from the specified container directory, falling back to defaultConfig if missing.
+ (instancetype)loadFromContainer:(NSURL *)containerURL;

/// Persists configuration atomically to config.json in the container directory.
- (BOOL)saveToContainer:(NSURL *)containerURL error:(NSError * _Nullable * _Nullable)error;

/// Returns enabled templates in display order.
- (NSArray<QNFTemplate *> *)enabledTemplates;

/// Looks up a template by ID, falling back to defaultTemplate or first template if requested.
- (nullable QNFTemplate *)templateWithId:(nullable NSString *)templateId fallbackToDefault:(BOOL)fallback;

/// Normalizes a file extension string (strips whitespace and leading dots).
+ (NSString *)normalizedExtension:(NSString *)rawExt;

@end

NS_ASSUME_NONNULL_END
