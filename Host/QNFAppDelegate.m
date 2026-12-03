#import "QNFAppDelegate.h"
#import "QNFExtensionManager.h"
#import "QNFPromptPanel.h"
#import "QNFSettingsWindow.h"
#import "../Shared/QNFConfig.h"
#import "../Shared/QNFConstants.h"
#import "../Shared/QNFFileCreator.h"

@interface QNFAppDelegate () <QNFSettingsWindowDelegate>
@property (nonatomic, strong) NSStatusItem *statusItem;
@property (nonatomic, strong) NSMenu *statusMenu;
@property (nonatomic, strong) QNFConfig *config;
@property (nonatomic, assign) BOOL systemPoweringOff;
@property (nonatomic, strong) NSMutableSet<NSString *> *handledActionIds;
@end

@implementation QNFAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    // Prevent duplicate menu bar icons if launched twice.
    pid_t myPid = NSProcessInfo.processInfo.processIdentifier;
    for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:kQNFHostBundleID]) {
        if (app.processIdentifier != myPid) {
            [NSApp terminate:nil];
            return;
        }
    }

    _handledActionIds = [NSMutableSet setWithCapacity:16];
    NSURL *container = [QNFConfig sharedContainerDirectoryURL];
    self.config = [QNFConfig loadFromContainer:container];
    if (self.config.didMigrate || ![[NSFileManager defaultManager] fileExistsAtPath:[QNFConfig configFileURLInContainer:container].path]) {
        [self.config saveToContainer:container error:nil];
    }

    [self installMinimalEditMainMenu];
    [self setupStatusItem];
    [self registerObservers];

    // Ensure the Finder Sync extension is registered and enabled automatically.
    [QNFExtensionManager ensureExtensionEnabledWithCompletion:nil];

    // Handle any action staged while the host app was launching.
    [self consumePendingActionIfPresent];
}

- (void)installMinimalEditMainMenu {
    // Accessory apps need a minimal Edit menu so Cmd+C/V/X/A/Z and Cmd+W work inside panels.
    NSMenu *mainMenu = [[NSMenu alloc] init];
    NSMenuItem *editRoot = [[NSMenuItem alloc] initWithTitle:@"Edit" action:nil keyEquivalent:@""];
    NSMenu *editMenu = [[NSMenu alloc] initWithTitle:@"Edit"];
    [editMenu addItemWithTitle:@"撤销" action:NSSelectorFromString(@"undo:") keyEquivalent:@"z"];
    [editMenu addItemWithTitle:@"重做" action:NSSelectorFromString(@"redo:") keyEquivalent:@"Z"];
    [editMenu addItem:[NSMenuItem separatorItem]];
    [editMenu addItemWithTitle:@"剪切" action:@selector(cut:) keyEquivalent:@"x"];
    [editMenu addItemWithTitle:@"拷贝" action:@selector(copy:) keyEquivalent:@"c"];
    [editMenu addItemWithTitle:@"粘贴" action:@selector(paste:) keyEquivalent:@"v"];
    [editMenu addItemWithTitle:@"全选" action:@selector(selectAll:) keyEquivalent:@"a"];
    [editMenu addItem:[NSMenuItem separatorItem]];
    [editMenu addItemWithTitle:@"关闭窗口" action:@selector(performClose:) keyEquivalent:@"w"];
    editRoot.submenu = editMenu;
    [mainMenu addItem:editRoot];
    NSApp.mainMenu = mainMenu;
}

- (void)setupStatusItem {
    NSStatusItem *item = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    NSImage *icon = [NSImage imageWithSystemSymbolName:@"doc.badge.plus"
                               accessibilityDescription:@"新建文件助手"];
    if (icon) {
        NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration configurationWithPointSize:15
                                                                                          weight:NSFontWeightRegular];
        NSImage *sized = [icon imageWithSymbolConfiguration:cfg] ?: icon;
        sized.template = YES;
        item.button.image = sized;
    } else {
        item.button.title = @"+文件";
    }
    item.button.toolTip = @"QuickNewFile — Finder 右键新建文件";

    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"QuickNewFile"];
    menu.delegate = self;
    item.menu = menu;

    self.statusItem = item;
    self.statusMenu = menu;
}

- (void)registerObservers {
    [[NSDistributedNotificationCenter defaultCenter] addObserver:self
                                                        selector:@selector(handleDistributedAction:)
                                                            name:kQNFNotificationAction
                                                          object:nil];

    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver:self
                                                           selector:@selector(onSystemWillPowerOff:)
                                                               name:NSWorkspaceWillPowerOffNotification
                                                             object:nil];
}

- (void)onSystemWillPowerOff:(NSNotification *)note {
    (void)note;
    self.systemPoweringOff = YES;
}

- (void)dealloc {
    [[NSDistributedNotificationCenter defaultCenter] removeObserver:self];
    [[[NSWorkspace sharedWorkspace] notificationCenter] removeObserver:self];
}

#pragma mark - NSMenuDelegate

- (void)menuWillOpen:(NSMenu *)menu {
    [menu removeAllItems];

    BOOL extEnabled = [QNFExtensionManager isFinderExtensionEnabled];
    NSMenuItem *statusRow = [[NSMenuItem alloc] initWithTitle:(extEnabled ? @"● Finder 右键扩展：已启用"
                                                                          : @"○ Finder 右键扩展：未启用")
                                                       action:nil
                                                keyEquivalent:@""];
    statusRow.enabled = NO;
    [menu addItem:statusRow];

    if (!extEnabled) {
        NSMenuItem *enableItem = [[NSMenuItem alloc] initWithTitle:@"立即启用右键新建文件"
                                                            action:@selector(onEnableExtension:)
                                                     keyEquivalent:@""];
        enableItem.target = self;
        [menu addItem:enableItem];

        NSMenuItem *sysItem = [[NSMenuItem alloc] initWithTitle:@"打开系统设置授权扩展..."
                                                         action:@selector(onOpenSystemSettings:)
                                                  keyEquivalent:@""];
        sysItem.target = self;
        [menu addItem:sysItem];
    }

    [menu addItem:[NSMenuItem separatorItem]];

    // Right-click menu style submenu
    NSMenuItem *modeItem = [[NSMenuItem alloc] initWithTitle:@"右键菜单样式" action:nil keyEquivalent:@""];
    NSMenu *modeSub = [[NSMenu alloc] initWithTitle:@"右键菜单样式"];
    NSArray<NSDictionary *> *modes = @[
        @{@"title": @"子菜单模式（显示多种类型 + 自定义名）", @"mode": @(QNFMenuModeSubmenu)},
        @{@"title": @"极速弹窗模式（点击直接输入文件名）",     @"mode": @(QNFMenuModePrompt)},
        @{@"title": @"一键直建模式（点击直接建默认文件）",     @"mode": @(QNFMenuModeInstant)},
    ];
    for (NSDictionary *entry in modes) {
        QNFMenuMode m = (QNFMenuMode)[entry[@"mode"] integerValue];
        NSMenuItem *mi = [[NSMenuItem alloc] initWithTitle:entry[@"title"]
                                                    action:@selector(onSelectMenuMode:)
                                             keyEquivalent:@""];
        mi.target = self;
        mi.tag = m;
        mi.state = (self.config.menuMode == m) ? NSControlStateValueOn : NSControlStateValueOff;
        [modeSub addItem:mi];
    }
    modeItem.submenu = modeSub;
    [menu addItem:modeItem];

    // Default file type submenu
    NSMenuItem *defItem = [[NSMenuItem alloc] initWithTitle:@"默认文件类型" action:nil keyEquivalent:@""];
    NSMenu *defSub = [[NSMenu alloc] initWithTitle:@"默认文件类型"];
    for (QNFTemplate *tpl in [self.config enabledTemplates]) {
        NSMenuItem *ti = [[NSMenuItem alloc] initWithTitle:tpl.displayLabel
                                                    action:@selector(onSelectDefaultTemplate:)
                                             keyEquivalent:@""];
        ti.target = self;
        ti.representedObject = tpl.templateId;
        ti.state = [tpl.templateId isEqualToString:self.config.defaultTemplateId]
            ? NSControlStateValueOn : NSControlStateValueOff;
        [defSub addItem:ti];
    }
    defItem.submenu = defSub;
    [menu addItem:defItem];

    NSMenuItem *promptToggleItem = [[NSMenuItem alloc] initWithTitle:@"新建时输入文件名"
                                                              action:@selector(onTogglePromptForName:)
                                                       keyEquivalent:@""];
    promptToggleItem.target = self;
    promptToggleItem.state = self.config.promptForName ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:promptToggleItem];

    NSMenuItem *settingsItem = [[NSMenuItem alloc] initWithTitle:@"模板与偏好设置..."
                                                          action:@selector(onOpenSettings:)
                                                   keyEquivalent:@","];
    settingsItem.target = self;
    [menu addItem:settingsItem];

    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *loginItem = [[NSMenuItem alloc] initWithTitle:@"开机自动启动"
                                                       action:@selector(onToggleLaunchAtLogin:)
                                                keyEquivalent:@""];
    loginItem.target = self;
    loginItem.state = [QNFExtensionManager isLaunchAtLoginEnabled] ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:loginItem];

    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"退出 QuickNewFile"
                                                      action:@selector(onQuit:)
                                               keyEquivalent:@"q"];
    quitItem.target = self;
    [menu addItem:quitItem];
}

#pragma mark - Menu Actions

- (IBAction)onEnableExtension:(id)sender {
    [QNFExtensionManager ensureExtensionEnabledWithCompletion:^(BOOL enabled) {
        if (!enabled) {
            [QNFExtensionManager openSystemExtensionSettings];
        }
    }];
}

- (IBAction)onOpenSystemSettings:(id)sender {
    [QNFExtensionManager openSystemExtensionSettings];
}

- (IBAction)onSelectMenuMode:(NSMenuItem *)sender {
    self.config.menuMode = (QNFMenuMode)sender.tag;
    [self persistConfig];
}

- (IBAction)onSelectDefaultTemplate:(NSMenuItem *)sender {
    if ([sender.representedObject isKindOfClass:[NSString class]]) {
        self.config.defaultTemplateId = (NSString *)sender.representedObject;
        [self persistConfig];
    }
}

- (IBAction)onTogglePromptForName:(id)sender {
    (void)sender;
    self.config.promptForName = !self.config.promptForName;
    [self persistConfig];
}

- (IBAction)onOpenSettings:(id)sender {
    [QNFSettingsWindow showWithConfig:self.config delegate:self];
}

- (IBAction)onToggleLaunchAtLogin:(id)sender {
    BOOL next = ![QNFExtensionManager isLaunchAtLoginEnabled];
    NSError *err = nil;
    if (![QNFExtensionManager setLaunchAtLoginEnabled:next error:&err]) {
        [self showErrorAlert:@"设置开机自动启动失败" message:(err.localizedDescription ?: @"无法操作 LaunchAgents。") offerPrivacySettings:NO];
    }
}

- (IBAction)onQuit:(id)sender {
    if (self.config.disableExtensionOnQuit && !self.systemPoweringOff) {
        [QNFExtensionManager setFinderExtensionEnabled:NO];
    }
    [NSApp terminate:nil];
}

#pragma mark - QNFSettingsWindowDelegate

- (void)settingsDidUpdateConfig:(QNFConfig *)config {
    self.config = config;
    [self persistConfig];
}

- (void)hideIfNoVisibleWindows {
    for (NSWindow *win in NSApp.windows) {
        if (win.visible && ![win.className containsString:@"NSStatusBar"]) {
            return;
        }
    }
    if (NSApp.isActive) {
        [NSApp hide:nil];
    }
}

- (void)settingsWindowDidClose {
    [self hideIfNoVisibleWindows];
}

- (void)persistConfig {
    [self.config saveToContainer:[QNFConfig sharedContainerDirectoryURL] error:nil];
}

#pragma mark - Action Dispatch from FinderSync Extension

- (void)consumePendingActionIfPresent {
    NSURL *container = [QNFConfig sharedContainerDirectoryURL];
    NSURL *pendingURL = [container URLByAppendingPathComponent:@"pending_action.json" isDirectory:NO];
    NSData *data = [NSData dataWithContentsOfURL:pendingURL];
    if (!data) {
        return;
    }
    [[NSFileManager defaultManager] removeItemAtURL:pendingURL error:nil];
    [self processActionJSONData:data];
}

- (void)handleDistributedAction:(NSNotification *)note {
    if (![note.object isKindOfClass:[NSString class]]) {
        return;
    }
    NSData *data = [(NSString *)note.object dataUsingEncoding:NSUTF8StringEncoding];
    if (data) {
        [self processActionJSONData:data];
    }
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    (void)sender;
    (void)flag;
    [self consumePendingActionIfPresent];
    return NO;
}

- (void)processActionJSONData:(NSData *)data {
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![obj isKindOfClass:[NSDictionary class]]) {
        return;
    }
    NSDictionary *payload = (NSDictionary *)obj;
    NSString *actionId = payload[@"actionId"];
    if ([actionId isKindOfClass:[NSString class]] && actionId.length > 0) {
        if ([self.handledActionIds containsObject:actionId]) {
            return;
        }
        if (self.handledActionIds.count > 64) {
            [self.handledActionIds removeAllObjects];
        }
        [self.handledActionIds addObject:actionId];
    }
    NSString *dirPath = payload[@"dir"];
    NSString *mode = payload[@"mode"];
    NSString *templateId = payload[@"templateId"];

    if (![dirPath isKindOfClass:[NSString class]] || dirPath.length == 0) {
        return;
    }
    NSURL *dirURL = [NSURL fileURLWithPath:dirPath isDirectory:YES];
    NSURL *container = [QNFConfig sharedContainerDirectoryURL];
    NSURL *templatesDir = [QNFConfig templatesDirectoryURLInContainer:container];

    // Reload latest config in case settings were modified.
    self.config = [QNFConfig loadFromContainer:container];

    BOOL isTemplateMode = [mode isEqualToString:@"template"];
    QNFTemplate *tpl = isTemplateMode
        ? [self.config templateWithId:templateId fallbackToDefault:YES]
        : [self.config templateWithId:self.config.defaultTemplateId fallbackToDefault:YES];

    if ([mode isEqualToString:@"prompt"] || self.config.promptForName) {
        NSString *stem = tpl.defaultStem.length > 0 ? tpl.defaultStem : @"未命名";
        NSString *ext = tpl.ext.length > 0 ? tpl.ext : @"txt";
        NSString *suggested = [QNFFileCreator suggestedUniqueFileNameWithStem:stem
                                                                    extension:ext
                                                                  inDirectory:dirURL];
        QNFTemplate *activeTpl = isTemplateMode ? tpl : nil;

        [QNFPromptPanel showForDirectory:dirURL
                         defaultFileName:suggested
                         openAfterCreate:self.config.openAfterCreate
                           submitHandler:^NSString * _Nullable(NSString *fileName, BOOL shouldOpen) {
            QNFTemplate *tplForName = nil;
            if (activeTpl != nil) {
                NSString *enteredExt = [QNFConfig normalizedExtension:fileName.pathExtension].lowercaseString;
                NSString *tplExt = [QNFConfig normalizedExtension:activeTpl.ext].lowercaseString;
                if (tplExt.length == 0 || [enteredExt isEqualToString:tplExt]) {
                    tplForName = activeTpl;
                }
            }
            NSError *err = nil;
            NSURL *created = [QNFFileCreator createFileNamed:fileName
                                                 inDirectory:dirURL
                                                withTemplate:tplForName
                                                templatesDir:templatesDir
                                                       error:&err];
            if (!created) {
                return err.localizedDescription ?: @"创建文件失败。";
            }
            [self finalizeCreatedFile:created openFile:shouldOpen];
            return nil;
        }
                           cancelHandler:^{
            [self hideIfNoVisibleWindows];
        }];
        return;
    }

    // Immediate template creation mode (when promptForName is disabled)
    if (!tpl) {
        return;
    }
    NSError *err = nil;
    NSURL *created = [QNFFileCreator createUniqueFileFromTemplate:tpl
                                                      inDirectory:dirURL
                                                     templatesDir:templatesDir
                                                            error:&err];
    if (!created) {
        NSInteger posixErr = [err.userInfo[@"POSIXErrno"] integerValue];
        BOOL isPerm = (posixErr == EACCES || posixErr == EPERM);
        [self showErrorAlert:@"无法新建文件"
                     message:(err.localizedDescription ?: @"发生未知错误。")
        offerPrivacySettings:isPerm];
        return;
    }
    [self finalizeCreatedFile:created openFile:self.config.openAfterCreate];
}

- (void)finalizeCreatedFile:(NSURL *)fileURL openFile:(BOOL)openFile {
    if (self.config.revealInFinder) {
        [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[fileURL]];
    }
    if (openFile) {
        [[NSWorkspace sharedWorkspace] openURL:fileURL];
    } else {
        [self hideIfNoVisibleWindows];
    }
}

- (void)showErrorAlert:(NSString *)title message:(NSString *)message offerPrivacySettings:(BOOL)offerPrivacy {
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = title;
    alert.informativeText = message;
    [alert addButtonWithTitle:@"好"];
    if (offerPrivacy) {
        [alert addButtonWithTitle:@"打开隐私设置..."];
    }
    NSModalResponse resp = [alert runModal];
    if (offerPrivacy && resp == NSAlertSecondButtonReturn) {
        NSURL *privacyURL = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders"];
        if (privacyURL) {
            [[NSWorkspace sharedWorkspace] openURL:privacyURL];
        }
    }
}

@end
