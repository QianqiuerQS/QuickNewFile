#import <Cocoa/Cocoa.h>
#import <FinderSync/FinderSync.h>
#import <os/log.h>
#import "../Shared/QNFConstants.h"
#import "../Shared/QNFConfig.h"

@interface FinderSync : FIFinderSync
@end

@implementation FinderSync {
    QNFConfig *_cachedConfig;
    uint64_t _cachedStamp;
    NSMutableDictionary<NSString *, NSImage *> *_iconCache;
    NSMutableDictionary<NSString *, NSString *> *_titleToTemplateId;
    NSURL *_lastTargetDirURL;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _iconCache = [NSMutableDictionary dictionaryWithCapacity:8];
        _titleToTemplateId = [NSMutableDictionary dictionaryWithCapacity:8];
        [FIFinderSyncController defaultController].directoryURLs = [NSSet setWithObject:[NSURL fileURLWithPath:@"/"]];
    }
    return self;
}

- (QNFConfig *)currentConfig {
    NSURL *container = [QNFConfig sharedContainerDirectoryURL];
    uint64_t stamp = [QNFConfig configModificationStampInContainer:container];
    if (_cachedConfig == nil || stamp != _cachedStamp) {
        _cachedConfig = [QNFConfig loadFromContainer:container];
        _cachedStamp = stamp;
    }
    return _cachedConfig;
}

- (nullable NSImage *)cachedSymbolNamed:(NSString *)symbolName {
    NSImage *cached = _iconCache[symbolName];
    if (cached) {
        return cached;
    }
    NSImage *img = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:nil];
    if (!img) {
        return nil;
    }
    NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration configurationWithPointSize:13.5
                                                                                      weight:NSFontWeightRegular];
    NSImage *configured = [img imageWithSymbolConfiguration:cfg] ?: img;
    configured.template = YES;
    _iconCache[symbolName] = configured;
    return configured;
}

- (NSString *)symbolNameForExtension:(NSString *)ext {
    NSString *lower = ext.lowercaseString;
    if ([lower isEqualToString:@"docx"] || [lower isEqualToString:@"doc"] || [lower isEqualToString:@"rtf"]) {
        return @"doc.richtext";
    }
    if ([lower isEqualToString:@"xlsx"] || [lower isEqualToString:@"xls"] || [lower isEqualToString:@"csv"]) {
        return @"tablecells";
    }
    if ([lower isEqualToString:@"pptx"] || [lower isEqualToString:@"ppt"]) {
        return @"play.rectangle";
    }
    if ([lower isEqualToString:@"sh"] || [lower isEqualToString:@"zsh"] || [lower isEqualToString:@"bash"]) {
        return @"terminal";
    }
    if ([lower isEqualToString:@"py"] || [lower isEqualToString:@"js"] || [lower isEqualToString:@"ts"] ||
        [lower isEqualToString:@"swift"] || [lower isEqualToString:@"c"] || [lower isEqualToString:@"m"] ||
        [lower isEqualToString:@"html"] || [lower isEqualToString:@"css"] || [lower isEqualToString:@"xml"]) {
        return @"chevron.left.forwardslash.chevron.right";
    }
    if ([lower isEqualToString:@"json"] || [lower isEqualToString:@"yaml"] || [lower isEqualToString:@"yml"]) {
        return @"curlybraces";
    }
    if ([lower isEqualToString:@"md"] || [lower isEqualToString:@"txt"]) {
        return @"doc.text";
    }
    return @"doc";
}

- (nullable NSURL *)resolveTargetDirectory {
    FIFinderSyncController *ctrl = [FIFinderSyncController defaultController];
    NSURL *targeted = [ctrl targetedURL];
    NSArray<NSURL *> *selected = [ctrl selectedItemURLs];
    NSURL *dirURL = nil;

    if (targeted && targeted.isFileURL) {
        BOOL isDir = NO;
        BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:targeted.path isDirectory:&isDir];
        BOOL isPackage = isDir && [[NSWorkspace sharedWorkspace] isFilePackageAtPath:targeted.path];
        if (exists && isDir && !isPackage) {
            dirURL = targeted;
        } else {
            dirURL = [targeted URLByDeletingLastPathComponent];
        }
    } else if (selected.firstObject.isFileURL) {
        dirURL = [selected.firstObject URLByDeletingLastPathComponent];
    }

    if (!dirURL || !dirURL.isFileURL) {
        return nil;
    }
    NSString *path = dirURL.path;
    if (path.length <= 1 || [path containsString:@"/.Trash"]) {
        return nil;
    }
    return dirURL;
}

- (NSMenuItem *)makeMenuItemWithTitle:(NSString *)title
                               action:(SEL)action
                           symbolName:(NSString *)symbolName
                                  tag:(NSInteger)tag {
    // FinderSync XPC does not serialize representedObject or arbitrary targets across processes;
    // identify items strictly via action selector, title, and tag.
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:@""];
    item.tag = tag;
    NSImage *icon = [self cachedSymbolNamed:symbolName];
    if (icon) {
        item.image = icon;
    }
    return item;
}

- (nullable NSMenu *)menuForMenuKind:(FIMenuKind)menuKind {
    if (menuKind != FIMenuKindContextualMenuForContainer && menuKind != FIMenuKindContextualMenuForItems) {
        return nil;
    }

    NSURL *dirURL = [self resolveTargetDirectory];
    if (!dirURL) {
        return nil;
    }
    _lastTargetDirURL = dirURL;

    QNFConfig *cfg = [self currentConfig];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@""];

    if (cfg.menuMode == QNFMenuModePrompt) {
        [menu addItem:[self makeMenuItemWithTitle:@"新建文件..."
                                           action:@selector(handlePromptNewFile:)
                                       symbolName:@"doc.badge.plus"
                                              tag:-1]];
        return menu;
    }

    if (cfg.menuMode == QNFMenuModeInstant) {
        QNFTemplate *tpl = [cfg templateWithId:cfg.defaultTemplateId fallbackToDefault:YES];
        if (!tpl) {
            return nil;
        }
        NSString *title = [NSString stringWithFormat:@"新建%@", tpl.displayLabel];
        [menu addItem:[self makeMenuItemWithTitle:title
                                           action:@selector(handleInstantNewFile:)
                                       symbolName:@"doc.badge.plus"
                                              tag:0]];
        return menu;
    }

    // QNFMenuModeSubmenu (default)
    NSMenuItem *rootItem = [[NSMenuItem alloc] initWithTitle:@"新建文件" action:nil keyEquivalent:@""];
    NSImage *rootIcon = [self cachedSymbolNamed:@"doc.badge.plus"];
    if (rootIcon) {
        rootItem.image = rootIcon;
    }

    NSMenu *sub = [[NSMenu alloc] initWithTitle:@"新建文件"];
    [sub addItem:[self makeMenuItemWithTitle:@"自定义文件名..."
                                      action:@selector(handlePromptNewFile:)
                                  symbolName:@"pencil"
                                         tag:-1]];

    [_titleToTemplateId removeAllObjects];
    NSArray<QNFTemplate *> *enabled = [cfg enabledTemplates];
    if (enabled.count > 0) {
        [sub addItem:[NSMenuItem separatorItem]];
        NSInteger idx = 0;
        BOOL addedCodeSeparator = NO;
        NSSet<NSString *> *codeIds = [NSSet setWithObjects:@"py", @"sh", @"json", @"yaml", @"html", @"xml", nil];
        for (QNFTemplate *tpl in enabled) {
            if (!addedCodeSeparator && idx > 0 && [codeIds containsObject:tpl.templateId]) {
                [sub addItem:[NSMenuItem separatorItem]];
                addedCodeSeparator = YES;
            }
            NSString *label = tpl.displayLabel;
            _titleToTemplateId[label] = tpl.templateId;
            [sub addItem:[self makeMenuItemWithTitle:label
                                              action:@selector(handleTemplateNewFile:)
                                          symbolName:[self symbolNameForExtension:tpl.ext]
                                                 tag:idx]];
            idx++;
        }
    }

    rootItem.submenu = sub;
    [menu addItem:rootItem];
    return menu;
}

- (IBAction)handlePromptNewFile:(id)sender {
    (void)sender;
    NSURL *dirURL = [self resolveTargetDirectory] ?: _lastTargetDirURL;
    if (!dirURL) {
        os_log_error(OS_LOG_DEFAULT, "QuickNewFileExt: missing target directory in handlePromptNewFile");
        return;
    }
    [self dispatchPayload:@{@"dir": dirURL.path, @"mode": @"prompt"}];
}

- (IBAction)handleInstantNewFile:(id)sender {
    (void)sender;
    NSURL *dirURL = [self resolveTargetDirectory] ?: _lastTargetDirURL;
    if (!dirURL) {
        os_log_error(OS_LOG_DEFAULT, "QuickNewFileExt: missing target directory in handleInstantNewFile");
        return;
    }
    QNFConfig *cfg = [self currentConfig];
    QNFTemplate *tpl = [cfg templateWithId:cfg.defaultTemplateId fallbackToDefault:YES];
    if (!tpl) {
        return;
    }
    [self dispatchPayload:@{@"dir": dirURL.path, @"mode": @"template", @"templateId": tpl.templateId}];
}

- (IBAction)handleTemplateNewFile:(id)sender {
    NSURL *dirURL = [self resolveTargetDirectory] ?: _lastTargetDirURL;
    if (!dirURL) {
        os_log_error(OS_LOG_DEFAULT, "QuickNewFileExt: missing target directory in handleTemplateNewFile");
        return;
    }

    QNFConfig *cfg = [self currentConfig];
    NSString *templateId = nil;
    if ([sender isKindOfClass:[NSMenuItem class]]) {
        NSMenuItem *item = (NSMenuItem *)sender;
        if (item.title.length > 0) {
            templateId = _titleToTemplateId[item.title];
            if (!templateId) {
                for (QNFTemplate *tpl in [cfg enabledTemplates]) {
                    if ([tpl.displayLabel isEqualToString:item.title]) {
                        templateId = tpl.templateId;
                        break;
                    }
                }
            }
        }
        if (!templateId && item.tag >= 0) {
            NSArray<QNFTemplate *> *enabled = [cfg enabledTemplates];
            if ((NSUInteger)item.tag < enabled.count) {
                templateId = enabled[(NSUInteger)item.tag].templateId;
            }
        }
    }
    if (!templateId) {
        templateId = cfg.defaultTemplateId ?: @"txt";
    }

    [self dispatchPayload:@{@"dir": dirURL.path, @"mode": @"template", @"templateId": templateId}];
}

- (void)dispatchPayload:(NSDictionary *)payloadObj {
    NSMutableDictionary *mutable = [payloadObj mutableCopy];
    mutable[@"actionId"] = [[NSUUID UUID] UUIDString];
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:mutable options:0 error:nil];
    if (!jsonData) {
        return;
    }
    NSString *jsonString = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
    if (!jsonString) {
        return;
    }

    NSArray<NSRunningApplication *> *running =
        [NSRunningApplication runningApplicationsWithBundleIdentifier:kQNFHostBundleID];
    if (running.count > 0) {
        [[NSDistributedNotificationCenter defaultCenter] postNotificationName:kQNFNotificationAction
                                                                       object:jsonString
                                                                     userInfo:nil
                                                           deliverImmediately:YES];
        return;
    }

    // Host app isn't running (or wasn't visible to sandbox): stage pending action AND post notification.
    NSURL *container = [QNFConfig sharedContainerDirectoryURL];
    [[NSFileManager defaultManager] createDirectoryAtURL:container
                             withIntermediateDirectories:YES
                                              attributes:nil
                                                   error:nil];
    NSURL *pendingURL = [container URLByAppendingPathComponent:@"pending_action.json" isDirectory:NO];
    [jsonData writeToURL:pendingURL options:NSDataWritingAtomic error:nil];

    [[NSDistributedNotificationCenter defaultCenter] postNotificationName:kQNFNotificationAction
                                                                   object:jsonString
                                                                 userInfo:nil
                                                       deliverImmediately:YES];

    // Bundle layout: QuickNewFile.app/Contents/PlugIns/QuickNewFileExt.appex
    NSURL *hostAppURL = [[[[[NSBundle mainBundle] bundleURL] URLByDeletingLastPathComponent]
                          URLByDeletingLastPathComponent] URLByDeletingLastPathComponent];
    NSWorkspaceOpenConfiguration *openCfg = [NSWorkspaceOpenConfiguration configuration];
    openCfg.activates = NO;
    [[NSWorkspace sharedWorkspace] openApplicationAtURL:hostAppURL
                                          configuration:openCfg
                                      completionHandler:nil];
}

@end
