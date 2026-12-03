#import "QNFSettingsWindow.h"
#import "QNFExtensionManager.h"

@interface QNFSettingsController : NSObject <NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) QNFConfig *config;
@property (nonatomic, weak) id<QNFSettingsWindowDelegate> delegate;

@property (nonatomic, strong) NSTextField *extStatusLabel;
@property (nonatomic, strong) NSButton *extActionBtn;
@property (nonatomic, strong) NSButton *modeSubmenuRadio;
@property (nonatomic, strong) NSButton *modePromptRadio;
@property (nonatomic, strong) NSButton *modeInstantRadio;
@property (nonatomic, strong) NSButton *promptForNameCheck;
@property (nonatomic, strong) NSButton *revealCheck;
@property (nonatomic, strong) NSButton *openCheck;
@property (nonatomic, strong) NSButton *disableOnQuitCheck;
@property (nonatomic, strong) NSButton *loginItemCheck;
@property (nonatomic, strong) NSTableView *tableView;
@end

static QNFSettingsController *gSettingsCtrl = nil;

@implementation QNFSettingsController

- (instancetype)initWithConfig:(QNFConfig *)config delegate:(id<QNFSettingsWindowDelegate>)delegate {
    self = [super init];
    if (self) {
        _config = config;
        _delegate = delegate;
        [self buildWindow];
        [self refreshControls];
    }
    return self;
}

- (void)buildWindow {
    CGFloat w = 540.0;
    CGFloat h = 524.0;
    NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, w, h)
                                                styleMask:(NSWindowStyleMaskTitled |
                                                           NSWindowStyleMaskClosable)
                                                  backing:NSBackingStoreBuffered
                                                    defer:NO];
    win.title = @"QuickNewFile 模板与偏好设置";
    win.releasedWhenClosed = NO;
    win.delegate = self;
    [win center];
    self.window = win;

    NSView *root = win.contentView;
    CGFloat y = h - 42.0;

    // Extension status banner
    NSBox *statusBox = [[NSBox alloc] initWithFrame:NSMakeRect(20, y - 16, w - 40, 42)];
    statusBox.boxType = NSBoxCustom;
    statusBox.cornerRadius = 8.0;
    statusBox.fillColor = [NSColor controlBackgroundColor];
    statusBox.borderColor = [NSColor separatorColor];
    statusBox.borderWidth = 1.0;
    [root addSubview:statusBox];

    NSTextField *extLabel = [NSTextField labelWithString:@"Finder 扩展状态：检查中..."];
    extLabel.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium];
    extLabel.frame = NSMakeRect(12, 11, 270, 18);
    [statusBox.contentView addSubview:extLabel];
    self.extStatusLabel = extLabel;

    NSButton *enableBtn = [NSButton buttonWithTitle:@"一键启用" target:self action:@selector(onEnableExt:)];
    enableBtn.frame = NSMakeRect(w - 224, 6, 84, 28);
    [statusBox.contentView addSubview:enableBtn];
    self.extActionBtn = enableBtn;

    NSButton *sysBtn = [NSButton buttonWithTitle:@"系统设置..." target:self action:@selector(onOpenSysSettings:)];
    sysBtn.frame = NSMakeRect(w - 134, 6, 86, 28);
    [statusBox.contentView addSubview:sysBtn];

    y -= 42.0;
    NSTextField *modeHdr = [NSTextField labelWithString:@"右键菜单样式"];
    modeHdr.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightSemibold];
    modeHdr.frame = NSMakeRect(20, y, 200, 18);
    [root addSubview:modeHdr];

    y -= 24.0;
    self.modeSubmenuRadio = [NSButton radioButtonWithTitle:@"子菜单模式（显示「新建文件 ▸」，含自定义命名与各模板）"
                                                    target:self
                                                    action:@selector(onModeChanged:)];
    self.modeSubmenuRadio.tag = QNFMenuModeSubmenu;
    self.modeSubmenuRadio.frame = NSMakeRect(24, y, w - 48, 18);
    [root addSubview:self.modeSubmenuRadio];

    y -= 22.0;
    self.modePromptRadio = [NSButton radioButtonWithTitle:@"极速弹窗模式（右键点击「新建文件...」直接输入文件名）"
                                                   target:self
                                                   action:@selector(onModeChanged:)];
    self.modePromptRadio.tag = QNFMenuModePrompt;
    self.modePromptRadio.frame = NSMakeRect(24, y, w - 48, 18);
    [root addSubview:self.modePromptRadio];

    y -= 22.0;
    self.modeInstantRadio = [NSButton radioButtonWithTitle:@"一键直建模式（右键点击直接新建当前默认类型文件）"
                                                    target:self
                                                    action:@selector(onModeChanged:)];
    self.modeInstantRadio.tag = QNFMenuModeInstant;
    self.modeInstantRadio.frame = NSMakeRect(24, y, w - 48, 18);
    [root addSubview:self.modeInstantRadio];

    y -= 30.0;
    NSTextField *behHdr = [NSTextField labelWithString:@"常规与内存设置"];
    behHdr.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightSemibold];
    behHdr.frame = NSMakeRect(20, y, 200, 18);
    [root addSubview:behHdr];

    y -= 22.0;
    self.promptForNameCheck = [NSButton checkboxWithTitle:@"新建时输入文件名（取消勾选则直接创建默认文件名）"
                                                   target:self
                                                   action:@selector(onBehaviorChanged:)];
    self.promptForNameCheck.frame = NSMakeRect(24, y, w - 48, 18);
    [root addSubview:self.promptForNameCheck];

    y -= 22.0;
    self.revealCheck = [NSButton checkboxWithTitle:@"创建后在 Finder 中高亮选中该文件"
                                            target:self
                                            action:@selector(onBehaviorChanged:)];
    self.revealCheck.frame = NSMakeRect(24, y, 260, 18);
    [root addSubview:self.revealCheck];

    self.openCheck = [NSButton checkboxWithTitle:@"创建后自动打开"
                                          target:self
                                          action:@selector(onBehaviorChanged:)];
    self.openCheck.frame = NSMakeRect(300, y, 200, 18);
    [root addSubview:self.openCheck];

    y -= 22.0;
    self.disableOnQuitCheck = [NSButton checkboxWithTitle:@"退出时自动停用 Finder 扩展（彻底释放扩展内存）"
                                                   target:self
                                                   action:@selector(onBehaviorChanged:)];
    self.disableOnQuitCheck.frame = NSMakeRect(24, y, 330, 18);
    [root addSubview:self.disableOnQuitCheck];

    self.loginItemCheck = [NSButton checkboxWithTitle:@"开机自动启动"
                                               target:self
                                               action:@selector(onLoginItemToggled:)];
    self.loginItemCheck.frame = NSMakeRect(370, y, 140, 18);
    [root addSubview:self.loginItemCheck];

    y -= 30.0;
    NSTextField *tplHdr = [NSTextField labelWithString:@"文件模板（右键子菜单中展示的项目）"];
    tplHdr.font = [NSFont systemFontOfSize:12.5 weight:NSFontWeightSemibold];
    tplHdr.frame = NSMakeRect(20, y, 320, 18);
    [root addSubview:tplHdr];

    CGFloat tableHeight = 164.0;
    CGFloat tableY = y - tableHeight - 8.0;
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(20, tableY, w - 40, tableHeight)];
    scroll.hasVerticalScroller = YES;
    scroll.borderType = NSBezelBorder;
    [root addSubview:scroll];

    NSTableView *tv = [[NSTableView alloc] initWithFrame:scroll.bounds];
    tv.dataSource = self;
    tv.delegate = self;
    tv.rowHeight = 24.0;
    tv.usesAlternatingRowBackgroundColors = YES;

    NSTableColumn *colEnabled = [[NSTableColumn alloc] initWithIdentifier:@"enabled"];
    colEnabled.title = @"启用";
    colEnabled.width = 42.0;
    [tv addTableColumn:colEnabled];

    NSTableColumn *colTitle = [[NSTableColumn alloc] initWithIdentifier:@"title"];
    colTitle.title = @"名称";
    colTitle.width = 165.0;
    [tv addTableColumn:colTitle];

    NSTableColumn *colExt = [[NSTableColumn alloc] initWithIdentifier:@"ext"];
    colExt.title = @"扩展名";
    colExt.width = 80.0;
    [tv addTableColumn:colExt];

    NSTableColumn *colKind = [[NSTableColumn alloc] initWithIdentifier:@"kind"];
    colKind.title = @"类型 / 备注";
    colKind.width = 175.0;
    [tv addTableColumn:colKind];

    scroll.documentView = tv;
    self.tableView = tv;

    CGFloat btnY = 16.0;
    NSButton *addTextBtn = [NSButton buttonWithTitle:@"+ 添加文本模板" target:self action:@selector(onAddTextTemplate:)];
    addTextBtn.frame = NSMakeRect(20, btnY, 118, 28);
    [root addSubview:addTextBtn];

    NSButton *importBtn = [NSButton buttonWithTitle:@"+ 导入模板文件" target:self action:@selector(onImportTemplate:)];
    importBtn.frame = NSMakeRect(142, btnY, 118, 28);
    [root addSubview:importBtn];

    NSButton *defaultBtn = [NSButton buttonWithTitle:@"设为默认" target:self action:@selector(onSetDefaultTemplate:)];
    defaultBtn.frame = NSMakeRect(264, btnY, 76, 28);
    [root addSubview:defaultBtn];

    NSButton *delBtn = [NSButton buttonWithTitle:@"删除" target:self action:@selector(onDeleteTemplate:)];
    delBtn.frame = NSMakeRect(344, btnY, 56, 28);
    [root addSubview:delBtn];

    NSButton *upBtn = [NSButton buttonWithTitle:@"↑" target:self action:@selector(onMoveUp:)];
    upBtn.frame = NSMakeRect(404, btnY, 30, 28);
    [root addSubview:upBtn];

    NSButton *downBtn = [NSButton buttonWithTitle:@"↓" target:self action:@selector(onMoveDown:)];
    downBtn.frame = NSMakeRect(436, btnY, 30, 28);
    [root addSubview:downBtn];

    NSButton *resetBtn = [NSButton buttonWithTitle:@"重置" target:self action:@selector(onResetDefaults:)];
    resetBtn.frame = NSMakeRect(470, btnY, 50, 28);
    [root addSubview:resetBtn];
}

- (void)refreshControls {
    BOOL extEnabled = [QNFExtensionManager isFinderExtensionEnabled];
    self.extStatusLabel.stringValue = extEnabled
        ? @"Finder 扩展状态：● 已启用（右键菜单已就绪）"
        : @"Finder 扩展状态：● 未启用（请点击启用）";
    self.extStatusLabel.textColor = extEnabled ? [NSColor systemGreenColor] : [NSColor systemOrangeColor];
    self.extActionBtn.enabled = !extEnabled;

    self.modeSubmenuRadio.state = (self.config.menuMode == QNFMenuModeSubmenu) ? NSControlStateValueOn : NSControlStateValueOff;
    self.modePromptRadio.state = (self.config.menuMode == QNFMenuModePrompt) ? NSControlStateValueOn : NSControlStateValueOff;
    self.modeInstantRadio.state = (self.config.menuMode == QNFMenuModeInstant) ? NSControlStateValueOn : NSControlStateValueOff;

    self.promptForNameCheck.state = self.config.promptForName ? NSControlStateValueOn : NSControlStateValueOff;
    self.revealCheck.state = self.config.revealInFinder ? NSControlStateValueOn : NSControlStateValueOff;
    self.openCheck.state = self.config.openAfterCreate ? NSControlStateValueOn : NSControlStateValueOff;
    self.disableOnQuitCheck.state = self.config.disableExtensionOnQuit ? NSControlStateValueOn : NSControlStateValueOff;
    self.loginItemCheck.state = [QNFExtensionManager isLaunchAtLoginEnabled] ? NSControlStateValueOn : NSControlStateValueOff;

    [self.tableView reloadData];
}

- (void)notifyUpdated {
    if ([self.delegate respondsToSelector:@selector(settingsDidUpdateConfig:)]) {
        [self.delegate settingsDidUpdateConfig:self.config];
    }
    [self refreshControls];
}

- (IBAction)onEnableExt:(id)sender {
    [QNFExtensionManager ensureExtensionEnabledWithCompletion:^(BOOL enabled) {
        [self refreshControls];
        if (!enabled) {
            [QNFExtensionManager openSystemExtensionSettings];
        }
    }];
}

- (IBAction)onOpenSysSettings:(id)sender {
    [QNFExtensionManager openSystemExtensionSettings];
}

- (IBAction)onModeChanged:(NSButton *)sender {
    self.config.menuMode = (QNFMenuMode)sender.tag;
    [self notifyUpdated];
}

- (IBAction)onBehaviorChanged:(id)sender {
    self.config.promptForName = (self.promptForNameCheck.state == NSControlStateValueOn);
    self.config.revealInFinder = (self.revealCheck.state == NSControlStateValueOn);
    self.config.openAfterCreate = (self.openCheck.state == NSControlStateValueOn);
    self.config.disableExtensionOnQuit = (self.disableOnQuitCheck.state == NSControlStateValueOn);
    [self notifyUpdated];
}

- (IBAction)onLoginItemToggled:(NSButton *)sender {
    BOOL enable = (sender.state == NSControlStateValueOn);
    NSError *err = nil;
    if (![QNFExtensionManager setLaunchAtLoginEnabled:enable error:&err]) {
        sender.state = enable ? NSControlStateValueOff : NSControlStateValueOn;
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"设置开机自启动失败";
        alert.informativeText = err.localizedDescription ?: @"无法写入 LaunchAgents。";
        [alert beginSheetModalForWindow:self.window completionHandler:nil];
    }
}

- (IBAction)onAddTextTemplate:(id)sender {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"添加文本模板";
    alert.informativeText = @"输入模板名称、文件扩展名以及可选的初始内容。";
    [alert addButtonWithTitle:@"添加"];
    [alert addButtonWithTitle:@"取消"];

    NSView *acc = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 320, 128)];
    NSTextField *titleField = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 98, 210, 24)];
    titleField.placeholderString = @"名称（如：YAML 配置）";
    [acc addSubview:titleField];

    NSTextField *extField = [[NSTextField alloc] initWithFrame:NSMakeRect(220, 98, 100, 24)];
    extField.placeholderString = @"后缀（yaml）";
    [acc addSubview:extField];

    NSTextField *contentField = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 30, 320, 58)];
    contentField.placeholderString = @"初始文件内容（可留空）";
    [acc addSubview:contentField];

    NSButton *execCheck = [NSButton checkboxWithTitle:@"赋予可执行权限 (chmod +x)" target:nil action:nil];
    execCheck.frame = NSMakeRect(0, 4, 240, 20);
    [acc addSubview:execCheck];

    alert.accessoryView = acc;
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse resp) {
        if (resp != NSAlertFirstButtonReturn) {
            return;
        }
        NSString *ext = [QNFConfig normalizedExtension:extField.stringValue];
        NSString *title = [titleField.stringValue stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (title.length == 0) {
            title = ext.length > 0 ? [NSString stringWithFormat:@"%@ 文件", ext.uppercaseString] : @"空白文件";
        }
        QNFTemplate *tpl = [[QNFTemplate alloc] initWithDictionary:@{
            @"id": [[NSUUID UUID] UUIDString],
            @"title": title,
            @"ext": ext,
            @"defaultStem": @"未命名",
            @"content": contentField.stringValue ?: @"",
            @"executable": @(execCheck.state == NSControlStateValueOn),
            @"enabled": @YES
        }];
        [self.config.templates addObject:tpl];
        [self notifyUpdated];
    }];
}

- (IBAction)onImportTemplate:(id)sender {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.title = @"选择文件作为模板（如 .docx、.xlsx、.pptx 等）";
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.allowsMultipleSelection = NO;
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse result) {
        if (result != NSModalResponseOK || !panel.URL) {
            return;
        }
        NSURL *srcURL = panel.URL;
        NSString *ext = [QNFConfig normalizedExtension:srcURL.pathExtension];
        NSString *stem = [srcURL.lastPathComponent stringByDeletingPathExtension];
        NSString *uuid = [[NSUUID UUID] UUIDString];
        NSString *storedName = ext.length > 0 ? [NSString stringWithFormat:@"%@.%@", uuid, ext] : uuid;

        NSURL *container = [QNFConfig sharedContainerDirectoryURL];
        NSURL *tplDir = [QNFConfig templatesDirectoryURLInContainer:container];
        [[NSFileManager defaultManager] createDirectoryAtURL:tplDir withIntermediateDirectories:YES attributes:nil error:nil];
        NSURL *dstURL = [tplDir URLByAppendingPathComponent:storedName isDirectory:NO];

        NSError *err = nil;
        if (![[NSFileManager defaultManager] copyItemAtURL:srcURL toURL:dstURL error:&err]) {
            NSAlert *a = [NSAlert alertWithError:err];
            [a beginSheetModalForWindow:self.window completionHandler:nil];
            return;
        }
        QNFTemplate *tpl = [[QNFTemplate alloc] initWithDictionary:@{
            @"id": uuid,
            @"title": stem.length > 0 ? stem : @"自定义模板",
            @"ext": ext,
            @"defaultStem": stem.length > 0 ? stem : @"未命名",
            @"templateFileName": storedName,
            @"executable": @NO,
            @"enabled": @YES
        }];
        [self.config.templates addObject:tpl];
        [self notifyUpdated];
    }];
}

- (IBAction)onSetDefaultTemplate:(id)sender {
    NSInteger row = self.tableView.selectedRow;
    if (row < 0 || row >= (NSInteger)self.config.templates.count) {
        return;
    }
    QNFTemplate *tpl = self.config.templates[(NSUInteger)row];
    self.config.defaultTemplateId = tpl.templateId;
    [self notifyUpdated];
}

- (IBAction)onDeleteTemplate:(id)sender {
    NSInteger row = self.tableView.selectedRow;
    if (row < 0 || row >= (NSInteger)self.config.templates.count) {
        return;
    }
    QNFTemplate *tpl = self.config.templates[(NSUInteger)row];
    if (tpl.templateFileName.length > 0) {
        NSURL *tplDir = [QNFConfig templatesDirectoryURLInContainer:[QNFConfig sharedContainerDirectoryURL]];
        NSURL *fileURL = [tplDir URLByAppendingPathComponent:tpl.templateFileName isDirectory:NO];
        [[NSFileManager defaultManager] removeItemAtURL:fileURL error:nil];
    }
    [self.config.templates removeObjectAtIndex:(NSUInteger)row];
    if ([self.config.defaultTemplateId isEqualToString:tpl.templateId] && self.config.templates.count > 0) {
        self.config.defaultTemplateId = self.config.templates.firstObject.templateId;
    }
    [self notifyUpdated];
}

- (void)moveSelectedByOffset:(NSInteger)delta {
    NSInteger row = self.tableView.selectedRow;
    NSInteger target = row + delta;
    if (row < 0 || target < 0 || target >= (NSInteger)self.config.templates.count) {
        return;
    }
    QNFTemplate *tpl = self.config.templates[(NSUInteger)row];
    [self.config.templates removeObjectAtIndex:(NSUInteger)row];
    [self.config.templates insertObject:tpl atIndex:(NSUInteger)target];
    [self notifyUpdated];
    [self.tableView selectRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger)target] byExtendingSelection:NO];
}

- (IBAction)onMoveUp:(id)sender {
    [self moveSelectedByOffset:-1];
}

- (IBAction)onMoveDown:(id)sender {
    [self moveSelectedByOffset:1];
}

- (IBAction)onResetDefaults:(id)sender {
    QNFConfig *def = [QNFConfig defaultConfig];
    self.config.templates = def.templates;
    self.config.defaultTemplateId = def.defaultTemplateId;
    [self notifyUpdated];
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return (NSInteger)self.config.templates.count;
}

- (nullable NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    QNFTemplate *tpl = self.config.templates[(NSUInteger)row];
    NSString *ident = tableColumn.identifier;

    if ([ident isEqualToString:@"enabled"]) {
        NSButton *cb = [NSButton checkboxWithTitle:@"" target:self action:@selector(onTemplateToggle:)];
        cb.tag = row;
        cb.state = tpl.enabled ? NSControlStateValueOn : NSControlStateValueOff;
        return cb;
    }

    NSTextField *label = [NSTextField labelWithString:@""];
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.font = [NSFont systemFontOfSize:12];
    if ([ident isEqualToString:@"title"]) {
        BOOL isDef = [tpl.templateId isEqualToString:self.config.defaultTemplateId];
        label.stringValue = isDef ? [NSString stringWithFormat:@"%@（默认）", tpl.title] : tpl.title;
    } else if ([ident isEqualToString:@"ext"]) {
        label.stringValue = tpl.ext.length > 0 ? [NSString stringWithFormat:@".%@", tpl.ext] : @"无扩展名";
    } else {
        if (tpl.templateFileName.length > 0) {
            label.stringValue = [tpl.templateFileName hasPrefix:@"blank."] ? @"内置标准空白文档" : @"导入的文件模板";
        } else if (tpl.executable) {
            label.stringValue = @"可执行脚本 (+x)";
        } else {
            label.stringValue = tpl.content.length > 0 ? @"含预设内容" : @"空白文本";
        }
    }
    return label;
}

- (IBAction)onTemplateToggle:(NSButton *)sender {
    NSInteger row = sender.tag;
    if (row >= 0 && row < (NSInteger)self.config.templates.count) {
        self.config.templates[(NSUInteger)row].enabled = (sender.state == NSControlStateValueOn);
        [self notifyUpdated];
    }
}

- (void)windowWillClose:(NSNotification *)notification {
    id<QNFSettingsWindowDelegate> del = self.delegate;
    self.window.delegate = nil;
    gSettingsCtrl = nil;
    if ([del respondsToSelector:@selector(settingsWindowDidClose)]) {
        [del settingsWindowDidClose];
    }
}

@end

@implementation QNFSettingsWindow

+ (void)showWithConfig:(QNFConfig *)config delegate:(id<QNFSettingsWindowDelegate>)delegate {
    if (!gSettingsCtrl) {
        gSettingsCtrl = [[QNFSettingsController alloc] initWithConfig:config delegate:delegate];
    } else {
        gSettingsCtrl.config = config;
        [gSettingsCtrl refreshControls];
    }
    [NSApp activateIgnoringOtherApps:YES];
    [gSettingsCtrl.window makeKeyAndOrderFront:nil];
}

+ (void)closeIfVisible {
    if (gSettingsCtrl) {
        [gSettingsCtrl.window close];
        gSettingsCtrl = nil;
    }
}

@end
