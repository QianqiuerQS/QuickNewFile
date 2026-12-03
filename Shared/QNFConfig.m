#import "QNFConfig.h"
#import "QNFConstants.h"
#include <pwd.h>
#include <sys/stat.h>
#include <unistd.h>

static const NSInteger kQNFCurrentSchemaVersion = 3;

static NSString *QNFStringValue(id val, NSString *fallback) {
    return [val isKindOfClass:[NSString class]] ? (NSString *)val : fallback;
}

static BOOL QNFBoolValue(id val, BOOL fallback) {
    return [val respondsToSelector:@selector(boolValue)] ? [val boolValue] : fallback;
}

@implementation QNFTemplate

- (instancetype)initWithDictionary:(NSDictionary *)dict {
    self = [super init];
    if (self) {
        _templateId = QNFStringValue(dict[@"id"], [[NSUUID UUID] UUIDString]);
        _title = QNFStringValue(dict[@"title"], @"新建文件");
        _ext = [QNFConfig normalizedExtension:QNFStringValue(dict[@"ext"], @"txt")];
        _defaultStem = QNFStringValue(dict[@"defaultStem"], @"未命名");
        if (_defaultStem.length == 0) {
            _defaultStem = @"未命名";
        }
        _content = QNFStringValue(dict[@"content"], @"");
        NSString *tplFile = dict[@"templateFileName"];
        _templateFileName = ([tplFile isKindOfClass:[NSString class]] && tplFile.length > 0) ? [tplFile copy] : nil;
        _executable = QNFBoolValue(dict[@"executable"], NO);
        _enabled = QNFBoolValue(dict[@"enabled"], YES);
    }
    return self;
}

- (NSDictionary *)toDictionary {
    NSMutableDictionary *dict = [NSMutableDictionary dictionaryWithDictionary:@{
        @"id": self.templateId ?: @"",
        @"title": self.title ?: @"新建文件",
        @"ext": self.ext ?: @"",
        @"defaultStem": self.defaultStem ?: @"未命名",
        @"content": self.content ?: @"",
        @"executable": @(self.executable),
        @"enabled": @(self.enabled)
    }];
    if (self.templateFileName.length > 0) {
        dict[@"templateFileName"] = self.templateFileName;
    }
    return dict;
}

- (id)copyWithZone:(NSZone *)zone {
    return [[QNFTemplate allocWithZone:zone] initWithDictionary:[self toDictionary]];
}

- (NSString *)displayLabel {
    if (self.ext.length > 0) {
        return [NSString stringWithFormat:@"%@ (.%@)", self.title, self.ext];
    }
    return self.title;
}

@end

@implementation QNFConfig

+ (NSString *)normalizedExtension:(NSString *)rawExt {
    NSString *trimmed = [rawExt stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([trimmed hasPrefix:@"."]) {
        trimmed = [trimmed substringFromIndex:1];
    }
    return trimmed;
}

+ (NSURL *)sharedContainerDirectoryURL {
    struct passwd *pw = getpwuid(getuid());
    NSString *realHome = pw && pw->pw_dir ? [NSString stringWithUTF8String:pw->pw_dir] : NSHomeDirectory();
    NSString *path = [[realHome stringByAppendingPathComponent:@"Library/Application Support"]
                      stringByAppendingPathComponent:kQNFAppName];
    return [NSURL fileURLWithPath:path isDirectory:YES];
}

+ (NSURL *)templatesDirectoryURLInContainer:(NSURL *)containerURL {
    return [containerURL URLByAppendingPathComponent:@"templates" isDirectory:YES];
}

+ (NSURL *)configFileURLInContainer:(NSURL *)containerURL {
    return [containerURL URLByAppendingPathComponent:@"config.json" isDirectory:NO];
}

+ (uint64_t)configModificationStampInContainer:(NSURL *)containerURL {
    NSURL *configURL = [self configFileURLInContainer:containerURL];
    struct stat st;
    if (stat(configURL.fileSystemRepresentation, &st) != 0) {
        return 0;
    }
    return (uint64_t)st.st_mtimespec.tv_sec * 1000000000ULL + (uint64_t)st.st_mtimespec.tv_nsec;
}

+ (NSArray<QNFTemplate *> *)builtInTemplates {
    NSString *htmlBoilerplate = @"<!DOCTYPE html>\n<html lang=\"zh-CN\">\n<head>\n  <meta charset=\"UTF-8\">\n  <title>Document</title>\n</head>\n<body>\n\n</body>\n</html>\n";
    NSArray<NSDictionary *> *specs = @[
        @{@"id": @"txt",  @"title": @"文本文档",              @"ext": @"txt",  @"defaultStem": @"未命名",   @"content": @"",                      @"executable": @NO,  @"enabled": @YES},
        @{@"id": @"md",   @"title": @"Markdown 文档",         @"ext": @"md",   @"defaultStem": @"未命名",   @"content": @"",                      @"executable": @NO,  @"enabled": @YES},
        @{@"id": @"docx", @"title": @"Word 文档",             @"ext": @"docx", @"defaultStem": @"新建文档", @"templateFileName": @"blank.docx", @"executable": @NO, @"enabled": @YES},
        @{@"id": @"xlsx", @"title": @"Excel 表格",            @"ext": @"xlsx", @"defaultStem": @"新建表格", @"templateFileName": @"blank.xlsx", @"executable": @NO, @"enabled": @YES},
        @{@"id": @"pptx", @"title": @"PowerPoint 演示",       @"ext": @"pptx", @"defaultStem": @"新建演示", @"templateFileName": @"blank.pptx", @"executable": @NO, @"enabled": @YES},
        @{@"id": @"ppt",  @"title": @"PowerPoint 97-2003 演示",@"ext": @"ppt", @"defaultStem": @"新建演示", @"templateFileName": @"blank.ppt",  @"executable": @NO, @"enabled": @YES},
        @{@"id": @"doc",  @"title": @"Word 97-2003 文档",     @"ext": @"doc",  @"defaultStem": @"新建文档", @"templateFileName": @"blank.doc",  @"executable": @NO, @"enabled": @NO},
        @{@"id": @"xls",  @"title": @"Excel 97-2003 表格",    @"ext": @"xls",  @"defaultStem": @"新建表格", @"templateFileName": @"blank.xls",  @"executable": @NO, @"enabled": @NO},
        @{@"id": @"rtf",  @"title": @"富文本文档",            @"ext": @"rtf",  @"defaultStem": @"未命名",   @"templateFileName": @"blank.rtf",  @"executable": @NO, @"enabled": @NO},
        @{@"id": @"csv",  @"title": @"CSV 表格",              @"ext": @"csv",  @"defaultStem": @"data",     @"content": @"",                      @"executable": @NO,  @"enabled": @NO},
        @{@"id": @"py",   @"title": @"Python 脚本",           @"ext": @"py",   @"defaultStem": @"script",   @"content": @"",                      @"executable": @NO,  @"enabled": @YES},
        @{@"id": @"sh",   @"title": @"Shell 脚本",            @"ext": @"sh",   @"defaultStem": @"script",   @"content": @"#!/usr/bin/env bash\n", @"executable": @YES, @"enabled": @YES},
        @{@"id": @"json", @"title": @"JSON 文件",             @"ext": @"json", @"defaultStem": @"data",     @"content": @"{}\n",                  @"executable": @NO,  @"enabled": @YES},
        @{@"id": @"yaml", @"title": @"YAML 配置",             @"ext": @"yaml", @"defaultStem": @"config",   @"content": @"",                      @"executable": @NO,  @"enabled": @NO},
        @{@"id": @"html", @"title": @"HTML 网页",             @"ext": @"html", @"defaultStem": @"index",    @"content": htmlBoilerplate,          @"executable": @NO,  @"enabled": @NO},
        @{@"id": @"xml",  @"title": @"XML 文件",              @"ext": @"xml",  @"defaultStem": @"data",     @"content": @"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n", @"executable": @NO, @"enabled": @NO},
    ];
    NSMutableArray<QNFTemplate *> *result = [NSMutableArray arrayWithCapacity:specs.count];
    for (NSDictionary *spec in specs) {
        [result addObject:[[QNFTemplate alloc] initWithDictionary:spec]];
    }
    return result;
}

+ (instancetype)defaultConfig {
    QNFConfig *cfg = [[QNFConfig alloc] init];
    cfg.schemaVersion = kQNFCurrentSchemaVersion;
    cfg.menuMode = QNFMenuModeSubmenu;
    cfg.defaultTemplateId = @"txt";
    cfg.promptForName = YES;
    cfg.revealInFinder = YES;
    cfg.openAfterCreate = NO;
    cfg.disableExtensionOnQuit = YES;
    cfg.templates = [[self builtInTemplates] mutableCopy];
    return cfg;
}

+ (QNFMenuMode)menuModeFromString:(NSString *)modeStr {
    if ([modeStr isEqualToString:@"prompt"]) {
        return QNFMenuModePrompt;
    }
    if ([modeStr isEqualToString:@"instant"]) {
        return QNFMenuModeInstant;
    }
    return QNFMenuModeSubmenu;
}

+ (NSString *)stringFromMenuMode:(QNFMenuMode)mode {
    switch (mode) {
        case QNFMenuModePrompt: return @"prompt";
        case QNFMenuModeInstant: return @"instant";
        case QNFMenuModeSubmenu:
        default: return @"submenu";
    }
}

+ (instancetype)loadFromContainer:(NSURL *)containerURL {
    NSURL *configURL = [self configFileURLInContainer:containerURL];
    NSData *data = [NSData dataWithContentsOfURL:configURL];
    if (!data) {
        return [self defaultConfig];
    }
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![json isKindOfClass:[NSDictionary class]]) {
        return [self defaultConfig];
    }
    NSDictionary *dict = (NSDictionary *)json;
    QNFConfig *cfg = [[QNFConfig alloc] init];
    id rawVer = dict[@"schemaVersion"];
    NSInteger loadedVer = [rawVer respondsToSelector:@selector(integerValue)] ? [rawVer integerValue] : 1;
    cfg.schemaVersion = loadedVer;
    cfg.menuMode = [self menuModeFromString:QNFStringValue(dict[@"menuMode"], @"submenu")];
    cfg.defaultTemplateId = QNFStringValue(dict[@"defaultTemplateId"], @"txt");
    cfg.promptForName = QNFBoolValue(dict[@"promptForName"], YES);
    cfg.revealInFinder = QNFBoolValue(dict[@"revealInFinder"], YES);
    cfg.openAfterCreate = QNFBoolValue(dict[@"openAfterCreate"], NO);
    cfg.disableExtensionOnQuit = QNFBoolValue(dict[@"disableExtensionOnQuit"], YES);

    NSMutableArray<QNFTemplate *> *loaded = [NSMutableArray array];
    NSMutableSet<NSString *> *existingIds = [NSMutableSet set];
    id rawTemplates = dict[@"templates"];
    if ([rawTemplates isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)rawTemplates) {
            if ([item isKindOfClass:[NSDictionary class]]) {
                QNFTemplate *t = [[QNFTemplate alloc] initWithDictionary:(NSDictionary *)item];
                [loaded addObject:t];
                [existingIds addObject:t.templateId];
            }
        }
    }
    if (loaded.count == 0) {
        loaded = [[self builtInTemplates] mutableCopy];
        cfg.didMigrate = YES;
    } else if (loadedVer < kQNFCurrentSchemaVersion) {
        NSSet<NSString *> *v1Defaults = [NSSet setWithObjects:@"txt", @"md", @"py", @"sh", @"json", nil];
        BOOL onlyV1Defaults = (loaded.count == v1Defaults.count && [existingIds isEqualToSet:v1Defaults]);
        if (loadedVer < 2 && onlyV1Defaults) {
            NSMutableDictionary<NSString *, QNFTemplate *> *oldById = [NSMutableDictionary dictionaryWithCapacity:loaded.count];
            for (QNFTemplate *t in loaded) {
                oldById[t.templateId] = t;
            }
            NSMutableArray<QNFTemplate *> *reordered = [NSMutableArray array];
            for (QNFTemplate *builtIn in [self builtInTemplates]) {
                QNFTemplate *existing = oldById[builtIn.templateId];
                [reordered addObject:(existing ?: builtIn)];
            }
            loaded = reordered;
        } else {
            for (QNFTemplate *builtIn in [self builtInTemplates]) {
                if (![existingIds containsObject:builtIn.templateId]) {
                    [loaded addObject:builtIn];
                }
            }
            if (loadedVer < 3) {
                NSSet<NSString *> *optInIds = [NSSet setWithObjects:@"doc", @"xls", @"rtf", @"csv", @"yaml", @"html", @"xml", nil];
                for (QNFTemplate *t in loaded) {
                    if ([optInIds containsObject:t.templateId]) {
                        t.enabled = NO;
                    }
                }
            }
        }
        cfg.didMigrate = YES;
    }
    cfg.schemaVersion = kQNFCurrentSchemaVersion;
    cfg.templates = loaded;
    return cfg;
}

- (BOOL)saveToContainer:(NSURL *)containerURL error:(NSError **)error {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm createDirectoryAtURL:containerURL withIntermediateDirectories:YES attributes:nil error:error]) {
        return NO;
    }
    NSURL *templatesDir = [QNFConfig templatesDirectoryURLInContainer:containerURL];
    if (![fm createDirectoryAtURL:templatesDir withIntermediateDirectories:YES attributes:nil error:error]) {
        return NO;
    }

    NSMutableArray<NSDictionary *> *serializedTemplates = [NSMutableArray arrayWithCapacity:self.templates.count];
    for (QNFTemplate *tpl in self.templates) {
        [serializedTemplates addObject:[tpl toDictionary]];
    }

    NSDictionary *payload = @{
        @"schemaVersion": @(self.schemaVersion > 0 ? self.schemaVersion : kQNFCurrentSchemaVersion),
        @"menuMode": [QNFConfig stringFromMenuMode:self.menuMode],
        @"defaultTemplateId": self.defaultTemplateId ?: @"txt",
        @"promptForName": @(self.promptForName),
        @"revealInFinder": @(self.revealInFinder),
        @"openAfterCreate": @(self.openAfterCreate),
        @"disableExtensionOnQuit": @(self.disableExtensionOnQuit),
        @"templates": serializedTemplates
    };

    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:NSJSONWritingPrettyPrinted error:error];
    if (!data) {
        return NO;
    }
    NSURL *configURL = [QNFConfig configFileURLInContainer:containerURL];
    return [data writeToURL:configURL options:NSDataWritingAtomic error:error];
}

- (NSArray<QNFTemplate *> *)enabledTemplates {
    NSMutableArray<QNFTemplate *> *result = [NSMutableArray array];
    for (QNFTemplate *tpl in self.templates) {
        if (tpl.enabled) {
            [result addObject:tpl];
        }
    }
    return result;
}

- (nullable QNFTemplate *)templateWithId:(nullable NSString *)templateId fallbackToDefault:(BOOL)fallback {
    if (templateId.length > 0) {
        for (QNFTemplate *tpl in self.templates) {
            if ([tpl.templateId isEqualToString:templateId]) {
                return tpl;
            }
        }
    }
    if (!fallback) {
        return nil;
    }
    for (QNFTemplate *tpl in self.templates) {
        if ([tpl.templateId isEqualToString:self.defaultTemplateId]) {
            return tpl;
        }
    }
    return self.templates.firstObject;
}

@end
