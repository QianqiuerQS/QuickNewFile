#import "QNFPromptPanel.h"

@interface QNFPromptPanelController : NSObject <NSWindowDelegate, NSTextFieldDelegate>
@property (nonatomic, strong) NSPanel *panel;
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *nameField;
@property (nonatomic, strong) NSTextField *errorLabel;
@property (nonatomic, strong) NSButton *openCheckbox;
@property (nonatomic, copy) QNFPromptSubmitHandler submitHandler;
@property (nonatomic, copy, nullable) dispatch_block_t cancelHandler;
@property (nonatomic, assign) BOOL finished;
@end

static QNFPromptPanelController *gActivePrompt = nil;

@implementation QNFPromptPanelController

- (instancetype)initWithDirectory:(NSURL *)directoryURL
                  defaultFileName:(NSString *)defaultFileName
                  openAfterCreate:(BOOL)defaultOpen
                    submitHandler:(QNFPromptSubmitHandler)submitHandler
                    cancelHandler:(nullable dispatch_block_t)cancelHandler {
    self = [super init];
    if (self) {
        _submitHandler = [submitHandler copy];
        _cancelHandler = [cancelHandler copy];
        [self buildUIForDirectory:directoryURL defaultFileName:defaultFileName openAfterCreate:defaultOpen];
    }
    return self;
}

- (void)buildUIForDirectory:(NSURL *)directoryURL
            defaultFileName:(NSString *)defaultFileName
            openAfterCreate:(BOOL)defaultOpen {
    CGFloat width = 380.0;
    CGFloat height = 148.0;

    NSPanel *panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, width, height)
                                                styleMask:(NSWindowStyleMaskTitled |
                                                           NSWindowStyleMaskClosable |
                                                           NSWindowStyleMaskFullSizeContentView)
                                                  backing:NSBackingStoreBuffered
                                                    defer:NO];
    panel.titlebarAppearsTransparent = YES;
    panel.titleVisibility = NSWindowTitleHidden;
    panel.level = NSFloatingWindowLevel;
    panel.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorTransient;
    panel.movableByWindowBackground = YES;
    panel.releasedWhenClosed = NO;
    panel.delegate = self;
    [panel standardWindowButton:NSWindowMiniaturizeButton].hidden = YES;
    [panel standardWindowButton:NSWindowZoomButton].hidden = YES;
    self.panel = panel;

    NSVisualEffectView *bg = [[NSVisualEffectView alloc] initWithFrame:NSMakeRect(0, 0, width, height)];
    bg.material = NSVisualEffectMaterialPopover;
    bg.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    bg.state = NSVisualEffectStateActive;
    panel.contentView = bg;

    NSImageView *iconView = [[NSImageView alloc] initWithFrame:NSMakeRect(18, height - 38, 18, 18)];
    iconView.image = [NSImage imageWithSystemSymbolName:@"doc.badge.plus" accessibilityDescription:nil];
    iconView.contentTintColor = [NSColor controlAccentColor];
    [bg addSubview:iconView];

    NSString *folderName = directoryURL.lastPathComponent.length > 0 ? directoryURL.lastPathComponent : directoryURL.path;
    NSTextField *titleLabel = [NSTextField labelWithString:[NSString stringWithFormat:@"在「%@」中新建文件", folderName]];
    titleLabel.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    titleLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    titleLabel.frame = NSMakeRect(42, height - 39, width - 76, 19);
    [bg addSubview:titleLabel];
    self.titleLabel = titleLabel;

    NSTextField *nameField = [[NSTextField alloc] initWithFrame:NSMakeRect(18, height - 76, width - 36, 28)];
    nameField.font = [NSFont systemFontOfSize:14];
    nameField.stringValue = defaultFileName;
    nameField.placeholderString = @"输入文件名，例如 notes.md 或 main.py";
    nameField.bezelStyle = NSTextFieldRoundedBezel;
    nameField.focusRingType = NSFocusRingTypeDefault;
    nameField.delegate = self;
    [bg addSubview:nameField];
    self.nameField = nameField;

    NSTextField *errorLabel = [NSTextField labelWithString:@""];
    errorLabel.font = [NSFont systemFontOfSize:11.5];
    errorLabel.textColor = [NSColor systemRedColor];
    errorLabel.hidden = YES;
    errorLabel.frame = NSMakeRect(18, height - 98, width - 36, 16);
    [bg addSubview:errorLabel];
    self.errorLabel = errorLabel;

    NSButton *openCheck = [NSButton checkboxWithTitle:@"创建后打开" target:nil action:nil];
    openCheck.font = [NSFont systemFontOfSize:12];
    openCheck.state = defaultOpen ? NSControlStateValueOn : NSControlStateValueOff;
    openCheck.frame = NSMakeRect(18, 16, 120, 20);
    [bg addSubview:openCheck];
    self.openCheckbox = openCheck;

    NSButton *cancelBtn = [NSButton buttonWithTitle:@"取消" target:self action:@selector(onCancel:)];
    cancelBtn.frame = NSMakeRect(width - 170, 12, 72, 28);
    cancelBtn.keyEquivalent = @"\033";
    [bg addSubview:cancelBtn];

    NSButton *createBtn = [NSButton buttonWithTitle:@"创建" target:self action:@selector(onSubmit:)];
    createBtn.frame = NSMakeRect(width - 90, 12, 72, 28);
    createBtn.keyEquivalent = @"\r";
    createBtn.bezelStyle = NSBezelStyleRounded;
    [bg addSubview:createBtn];
}

- (void)positionNearCursorAndShow:(NSString *)defaultFileName {
    NSPoint mouse = [NSEvent mouseLocation];
    NSScreen *targetScreen = [NSScreen mainScreen];
    for (NSScreen *scr in [NSScreen screens]) {
        if (NSPointInRect(mouse, scr.frame)) {
            targetScreen = scr;
            break;
        }
    }
    NSRect visible = targetScreen ? targetScreen.visibleFrame : NSMakeRect(0, 0, 1280, 800);
    NSRect frame = self.panel.frame;

    CGFloat x = mouse.x - frame.size.width * 0.5;
    CGFloat y = mouse.y - frame.size.height * 0.5;
    CGFloat minX = NSMinX(visible) + 12.0;
    CGFloat maxX = NSMaxX(visible) - frame.size.width - 12.0;
    CGFloat minY = NSMinY(visible) + 12.0;
    CGFloat maxY = NSMaxY(visible) - frame.size.height - 12.0;

    frame.origin.x = MIN(MAX(x, minX), MAX(minX, maxX));
    frame.origin.y = MIN(MAX(y, minY), MAX(minY, maxY));
    [self.panel setFrameOrigin:frame.origin];

    if ([NSApp respondsToSelector:@selector(activate)]) {
        [NSApp activate];
    }
    [NSApp activateIgnoringOtherApps:YES];
    [self.panel makeKeyAndOrderFront:nil];
    [self.panel orderFrontRegardless];
    [self.panel makeFirstResponder:self.nameField];

    // Select only the stem before the extension so typing replaces "未命名" cleanly.
    NSString *initial = defaultFileName;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.panel makeFirstResponder:self.nameField];
        NSText *editor = [self.panel fieldEditor:YES forObject:self.nameField];
        NSRange dotRange = [initial rangeOfString:@"." options:NSBackwardsSearch];
        if (dotRange.location != NSNotFound && dotRange.location > 0) {
            editor.selectedRange = NSMakeRange(0, dotRange.location);
        } else {
            editor.selectedRange = NSMakeRange(0, initial.length);
        }
    });
}

- (void)controlTextDidChange:(NSNotification *)obj {
    if (!self.errorLabel.hidden) {
        self.errorLabel.hidden = YES;
        self.errorLabel.stringValue = @"";
    }
}

- (IBAction)onSubmit:(id)sender {
    NSString *name = self.nameField.stringValue ?: @"";
    BOOL shouldOpen = (self.openCheckbox.state == NSControlStateValueOn);
    NSString *errMsg = self.submitHandler ? self.submitHandler(name, shouldOpen) : nil;
    if (errMsg.length > 0) {
        self.errorLabel.stringValue = errMsg;
        self.errorLabel.hidden = NO;
        [self.panel makeFirstResponder:self.nameField];
        return;
    }
    self.finished = YES;
    [self closeAndRelease];
}

- (IBAction)onCancel:(id)sender {
    self.finished = YES;
    dispatch_block_t cancel = self.cancelHandler;
    [self closeAndRelease];
    if (cancel) {
        cancel();
    }
}

- (void)windowWillClose:(NSNotification *)notification {
    if (!self.finished) {
        self.finished = YES;
        dispatch_block_t cancel = self.cancelHandler;
        gActivePrompt = nil;
        if (cancel) {
            cancel();
        }
    }
}

- (void)closeAndRelease {
    self.panel.delegate = nil;
    [self.panel orderOut:nil];
    if (gActivePrompt == self) {
        gActivePrompt = nil;
    }
}

@end

@implementation QNFPromptPanel

+ (void)showForDirectory:(NSURL *)directoryURL
         defaultFileName:(NSString *)defaultFileName
         openAfterCreate:(BOOL)defaultOpen
           submitHandler:(QNFPromptSubmitHandler)submitHandler
           cancelHandler:(nullable dispatch_block_t)cancelHandler {
    [self dismissIfVisible];
    QNFPromptPanelController *ctrl = [[QNFPromptPanelController alloc] initWithDirectory:directoryURL
                                                                         defaultFileName:defaultFileName
                                                                         openAfterCreate:defaultOpen
                                                                           submitHandler:submitHandler
                                                                           cancelHandler:cancelHandler];
    gActivePrompt = ctrl;
    [ctrl positionNearCursorAndShow:defaultFileName];
}

+ (void)dismissIfVisible {
    if (gActivePrompt) {
        [gActivePrompt closeAndRelease];
    }
}

@end
