#import <Foundation/Foundation.h>
#import "../Shared/QNFConfig.h"
#import "../Shared/QNFFileCreator.h"
#include <assert.h>
#include <sys/stat.h>

static int gPassed = 0;

#define ASSERT_TRUE(cond, msg) do { \
    if (!(cond)) { \
        fprintf(stderr, "FAIL [%s:%d]: %s\n", __FILE__, __LINE__, msg); \
        exit(1); \
    } \
    gPassed++; \
} while (0)

static NSURL *makeTempDir(void) {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:
        [NSString stringWithFormat:@"qnf_test_%@", [[NSUUID UUID] UUIDString]]];
    NSURL *url = [NSURL fileURLWithPath:path isDirectory:YES];
    NSError *err = nil;
    BOOL ok = [[NSFileManager defaultManager] createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:&err];
    assert(ok && err == nil);
    return url;
}

static void testConfigRoundTripAndDefaults(void) {
    NSURL *tmp = makeTempDir();
    @try {
        ASSERT_TRUE([QNFConfig configModificationStampInContainer:tmp] == 0, "missing config stamp should be 0");

        QNFConfig *def = [QNFConfig loadFromContainer:tmp];
        ASSERT_TRUE(def.menuMode == QNFMenuModeSubmenu, "default mode should be submenu");
        ASSERT_TRUE(def.promptForName == YES, "default promptForName should be YES");
        ASSERT_TRUE(def.templates.count == 16, "should have 16 built-in templates");
        ASSERT_TRUE([def enabledTemplates].count == 9, "should have 9 enabled templates by default");
        ASSERT_TRUE([def.defaultTemplateId isEqualToString:@"txt"], "default template should be txt");
        ASSERT_TRUE([def templateWithId:@"docx" fallbackToDefault:NO].enabled == YES, "built-in includes enabled docx");
        ASSERT_TRUE([def templateWithId:@"xlsx" fallbackToDefault:NO].enabled == YES, "built-in includes enabled xlsx");
        ASSERT_TRUE([def templateWithId:@"pptx" fallbackToDefault:NO].enabled == YES, "built-in includes enabled pptx");
        ASSERT_TRUE([def templateWithId:@"ppt" fallbackToDefault:NO].enabled == YES, "built-in includes enabled ppt");
        ASSERT_TRUE([def templateWithId:@"doc" fallbackToDefault:NO].enabled == NO, "doc disabled by default");
        ASSERT_TRUE([def templateWithId:@"xls" fallbackToDefault:NO].enabled == NO, "xls disabled by default");
        ASSERT_TRUE([def templateWithId:@"rtf" fallbackToDefault:NO].enabled == NO, "rtf disabled by default");
        ASSERT_TRUE([def templateWithId:@"xml" fallbackToDefault:NO].enabled == NO, "xml disabled by default");

        ASSERT_TRUE([[QNFConfig normalizedExtension:@"..txt "] isEqualToString:@"txt"], "normalizedExtension strips dots and spaces");

        def.menuMode = QNFMenuModePrompt;
        def.promptForName = NO;
        def.openAfterCreate = YES;
        def.disableExtensionOnQuit = NO;
        QNFTemplate *custom = [[QNFTemplate alloc] initWithDictionary:@{
            @"id": @"custom1",
            @"title": @"自定义 SQL",
            @"ext": @".sql",
            @"defaultStem": @"query",
            @"content": @"SELECT 1;\n",
            @"executable": @NO,
            @"enabled": @YES
        }];
        [def.templates addObject:custom];

        NSError *err = nil;
        BOOL saved = [def saveToContainer:tmp error:&err];
        ASSERT_TRUE(saved && err == nil, "config should save cleanly");
        ASSERT_TRUE([QNFConfig configModificationStampInContainer:tmp] > 0, "saved config stamp should be > 0");

        QNFConfig *reloaded = [QNFConfig loadFromContainer:tmp];
        ASSERT_TRUE(reloaded.menuMode == QNFMenuModePrompt, "reloaded menuMode matches");
        ASSERT_TRUE(reloaded.promptForName == NO, "reloaded promptForName matches");
        ASSERT_TRUE(reloaded.openAfterCreate == YES, "reloaded openAfterCreate matches");
        ASSERT_TRUE(reloaded.disableExtensionOnQuit == NO, "reloaded disableExtensionOnQuit matches");
        ASSERT_TRUE(reloaded.templates.count == 17, "reloaded templates count matches");
        ASSERT_TRUE(reloaded.didMigrate == NO, "v2 config should not report migration");

        QNFTemplate *found = [reloaded templateWithId:@"custom1" fallbackToDefault:NO];
        ASSERT_TRUE(found != nil && [found.ext isEqualToString:@"sql"] && [found.content isEqualToString:@"SELECT 1;\n"],
                    "custom template should reload accurately");
        ASSERT_TRUE([reloaded templateWithId:@"missing" fallbackToDefault:NO] == nil, "missing template without fallback returns nil");
        ASSERT_TRUE([reloaded templateWithId:@"missing" fallbackToDefault:YES] != nil, "missing template with fallback returns default");

        // Schema v1 migration: preserves existing templates & preferences, appends new built-ins
        NSDictionary *v1Dict = @{
            @"menuMode": @"instant",
            @"defaultTemplateId": @"txt",
            @"promptForName": @NO,
            @"templates": @[
                @{@"id": @"txt", @"title": @"文本文档", @"ext": @"txt", @"defaultStem": @"未命名", @"content": @"", @"enabled": @YES},
                @{@"id": @"mycustom", @"title": @"My Note", @"ext": @"note", @"defaultStem": @"n", @"content": @"", @"enabled": @YES}
            ]
        };
        NSData *v1Data = [NSJSONSerialization dataWithJSONObject:v1Dict options:0 error:nil];
        NSURL *cfgURL = [QNFConfig configFileURLInContainer:tmp];
        [v1Data writeToURL:cfgURL atomically:YES];
        QNFConfig *migrated = [QNFConfig loadFromContainer:tmp];
        ASSERT_TRUE(migrated.didMigrate == YES, "v1 config should migrate to v2");
        ASSERT_TRUE(migrated.menuMode == QNFMenuModeInstant && migrated.promptForName == NO, "migration preserves preferences");
        ASSERT_TRUE([migrated templateWithId:@"mycustom" fallbackToDefault:NO] != nil, "migration preserves custom templates");
        ASSERT_TRUE([migrated templateWithId:@"docx" fallbackToDefault:NO] != nil, "migration adds docx");
        ASSERT_TRUE([migrated templateWithId:@"ppt" fallbackToDefault:NO] != nil, "migration adds ppt");
        ASSERT_TRUE([migrated templateWithId:@"pptx" fallbackToDefault:NO] != nil, "migration adds pptx");
        ASSERT_TRUE([migrated templateWithId:@"doc" fallbackToDefault:NO].enabled == NO, "migration keeps doc unchecked");
        ASSERT_TRUE([migrated templateWithId:@"xml" fallbackToDefault:NO].enabled == NO, "migration keeps xml unchecked");

        // Corrupted JSON falls back cleanly
        [@"not-json" writeToURL:cfgURL atomically:YES encoding:NSUTF8StringEncoding error:nil];
        QNFConfig *corruptedFallback = [QNFConfig loadFromContainer:tmp];
        ASSERT_TRUE(corruptedFallback.templates.count == 16, "corrupted json should fall back to defaults");
    } @finally {
        [[NSFileManager defaultManager] removeItemAtURL:tmp error:nil];
    }
}

static void testFileNameValidation(void) {
    NSString *cleaned = nil;
    NSError *err = nil;
    ASSERT_TRUE(![QNFFileCreator validateFileName:@"" cleanedName:&cleaned error:&err], "empty name invalid");
    ASSERT_TRUE(![QNFFileCreator validateFileName:@"   " cleanedName:&cleaned error:&err], "whitespace name invalid");
    ASSERT_TRUE(![QNFFileCreator validateFileName:@"." cleanedName:&cleaned error:&err], "dot invalid");
    ASSERT_TRUE(![QNFFileCreator validateFileName:@".." cleanedName:&cleaned error:&err], "dotdot invalid");
    ASSERT_TRUE(![QNFFileCreator validateFileName:@"a/b.txt" cleanedName:&cleaned error:&err], "slash invalid");
    ASSERT_TRUE(![QNFFileCreator validateFileName:@"a:b.txt" cleanedName:&cleaned error:&err], "colon invalid");

    ASSERT_TRUE([QNFFileCreator validateFileName:@"测试文档 2026.md\n" cleanedName:&cleaned error:&err], "valid Chinese filename passes");
    ASSERT_TRUE([cleaned isEqualToString:@"测试文档 2026.md"], "newline stripped cleanly");
}

static void testUniqueAndExactFileCreation(void) {
    NSURL *tmp = makeTempDir();
    NSURL *workDir = [tmp URLByAppendingPathComponent:@"work" isDirectory:YES];
    NSURL *tplDir = [tmp URLByAppendingPathComponent:@"templates" isDirectory:YES];
    [[NSFileManager defaultManager] createDirectoryAtURL:workDir withIntermediateDirectories:YES attributes:nil error:nil];
    [[NSFileManager defaultManager] createDirectoryAtURL:tplDir withIntermediateDirectories:YES attributes:nil error:nil];

    @try {
        QNFTemplate *txtTpl = [[QNFTemplate alloc] initWithDictionary:@{
            @"id": @"txt", @"title": @"文本文档", @"ext": @"txt", @"defaultStem": @"未命名", @"content": @""
        }];
        NSError *err = nil;
        NSString *s1 = [QNFFileCreator suggestedUniqueFileNameWithStem:@"未命名" extension:@"txt" inDirectory:workDir];
        ASSERT_TRUE([s1 isEqualToString:@"未命名.txt"], "suggested first name is 未命名.txt");

        NSURL *u1 = [QNFFileCreator createUniqueFileFromTemplate:txtTpl inDirectory:workDir templatesDir:tplDir error:&err];
        ASSERT_TRUE([u1.lastPathComponent isEqualToString:@"未命名.txt"], "first unique file is 未命名.txt");

        NSString *s2 = [QNFFileCreator suggestedUniqueFileNameWithStem:@"未命名" extension:@"txt" inDirectory:workDir];
        ASSERT_TRUE([s2 isEqualToString:@"未命名 2.txt"], "suggested next name skips existing 未命名.txt");

        NSURL *u2 = [QNFFileCreator createUniqueFileFromTemplate:txtTpl inDirectory:workDir templatesDir:tplDir error:&err];
        ASSERT_TRUE([u2.lastPathComponent isEqualToString:@"未命名 2.txt"], "second unique file is 未命名 2.txt");

        NSURL *u3 = [QNFFileCreator createUniqueFileFromTemplate:txtTpl inDirectory:workDir templatesDir:tplDir error:&err];
        ASSERT_TRUE([u3.lastPathComponent isEqualToString:@"未命名 3.txt"], "third unique file is 未命名 3.txt");

        // Shell script executable + content check
        QNFTemplate *shTpl = [[QNFTemplate alloc] initWithDictionary:@{
            @"id": @"sh", @"title": @"Shell", @"ext": @"sh", @"defaultStem": @"run",
            @"content": @"#!/usr/bin/env bash\n", @"executable": @YES
        }];
        NSURL *shURL = [QNFFileCreator createUniqueFileFromTemplate:shTpl inDirectory:workDir templatesDir:tplDir error:&err];
        ASSERT_TRUE([shURL.lastPathComponent isEqualToString:@"run.sh"], "shell file created");
        NSString *shText = [NSString stringWithContentsOfURL:shURL encoding:NSUTF8StringEncoding error:nil];
        ASSERT_TRUE([shText isEqualToString:@"#!/usr/bin/env bash\n"], "shell content matches");
        struct stat st;
        ASSERT_TRUE(stat(shURL.fileSystemRepresentation, &st) == 0 && (st.st_mode & S_IXUSR) != 0, "shell script has +x bit");

        // Imported binary template copy
        const uint8_t bytes[] = {0x50, 0x4B, 0x03, 0x04, 0x14, 0x00};
        NSData *binData = [NSData dataWithBytes:bytes length:sizeof(bytes)];
        [binData writeToURL:[tplDir URLByAppendingPathComponent:@"sample.docx"] atomically:YES];
        QNFTemplate *docxTpl = [[QNFTemplate alloc] initWithDictionary:@{
            @"id": @"docx", @"title": @"Word", @"ext": @"docx", @"defaultStem": @"文档",
            @"templateFileName": @"sample.docx"
        }];
        NSURL *docxURL = [QNFFileCreator createUniqueFileFromTemplate:docxTpl inDirectory:workDir templatesDir:tplDir error:&err];
        NSData *copied = [NSData dataWithContentsOfURL:docxURL];
        ASSERT_TRUE([copied isEqualToData:binData], "imported binary template data copied verbatim");

        // Exact file creation + collision guard
        NSURL *exact = [QNFFileCreator createFileNamed:@"readme.md" inDirectory:workDir withTemplate:nil templatesDir:nil error:&err];
        ASSERT_TRUE(exact != nil && [exact.lastPathComponent isEqualToString:@"readme.md"], "exact file created");
        [@"keep" writeToURL:exact atomically:YES encoding:NSUTF8StringEncoding error:nil];

        NSURL *dup = [QNFFileCreator createFileNamed:@"readme.md" inDirectory:workDir withTemplate:nil templatesDir:nil error:&err];
        ASSERT_TRUE(dup == nil && err.code == QNFFileCreatorErrorAlreadyExists, "duplicate exact name rejected without overwrite");
        NSString *preserved = [NSString stringWithContentsOfURL:exact encoding:NSUTF8StringEncoding error:nil];
        ASSERT_TRUE([preserved isEqualToString:@"keep"], "existing file contents preserved");

        // Invalid directory
        NSURL *badDir = [tmp URLByAppendingPathComponent:@"does_not_exist" isDirectory:YES];
        NSURL *badRes = [QNFFileCreator createFileNamed:@"a.txt" inDirectory:badDir withTemplate:nil templatesDir:nil error:&err];
        ASSERT_TRUE(badRes == nil && err.code == QNFFileCreatorErrorInvalidDirectory, "nonexistent dir rejected");
    } @finally {
        [[NSFileManager defaultManager] removeItemAtURL:tmp error:nil];
    }
}

int main(void) {
    @autoreleasepool {
        testConfigRoundTripAndDefaults();
        testFileNameValidation();
        testUniqueAndExactFileCreation();
        printf("All %d assertions passed!\n", gPassed);
    }
    return 0;
}
