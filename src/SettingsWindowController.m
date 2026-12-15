#import "SettingsWindowController.h"
#import "SettingsKit.h"
#import "AppLanguage.h"
#import "ClipStore.h"
#import "Localization.h"
#import "Paster.h"
#import "Prefs.h"
#import <ServiceManagement/ServiceManagement.h>

@interface SettingsWindowController () <NSWindowDelegate>
@end

@implementation SettingsWindowController {
    NSSwitch *_launchAtLogin;
    NSSwitch *_checkUpdates;
    NSSwitch *_pasteDirectly;
    NSSwitch *_paused;
    NSPopUpButton *_shortcut;
    NSPopUpButton *_limit;
    NSTextField *_accessStatus;
    NSButton *_accessButton;
}

+ (instancetype)sharedController {
    static SettingsWindowController *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [[SettingsWindowController alloc] init]; });
    return instance;
}

- (instancetype)init {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 540, 500)
                                                   styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskFullSizeContentView
                                                     backing:NSBackingStoreBuffered
                                                       defer:YES];
    window.title = L(@"Clipline Settings");
    window.titlebarAppearsTransparent = YES;
    window.titleVisibility = NSWindowTitleHidden;
    window.movableByWindowBackground = YES;
    window.releasedWhenClosed = NO;
    self = [super initWithWindow:window];
    if (self) {
        window.delegate = self;
        [self buildUI];
    }
    return self;
}

- (void)buildUI {
    NSString *version = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";
    _launchAtLogin = [SettingsKit switchWithTarget:self action:@selector(toggleLogin:)];
    _checkUpdates = [SettingsKit switchWithTarget:self action:@selector(toggleUpdates:)];
    _pasteDirectly = [SettingsKit switchWithTarget:self action:@selector(togglePaste:)];
    _paused = [SettingsKit switchWithTarget:self action:@selector(togglePaused:)];
    NSButton *checkNow = [NSButton buttonWithTitle:L(@"Check Now") target:self action:@selector(checkNow:)];

    _shortcut = [NSPopUpButton new];
    for (NSValue *v in CliplineShortcuts()) {
        CliplineShortcut s;
        [v getValue:&s];
        [_shortcut addItemWithTitle:CliplineShortcutText(s)];
    }
    _shortcut.target = self;
    _shortcut.action = @selector(chooseShortcut:);

    _limit = [NSPopUpButton new];
    for (NSNumber *n in CliplineLimits()) {
        [_limit addItemWithTitle:[NSString stringWithFormat:L(@"%ld items"), (long)n.integerValue]];
        _limit.lastItem.tag = n.integerValue;
    }
    _limit.target = self;
    _limit.action = @selector(chooseLimit:);

    _accessButton = [NSButton buttonWithTitle:L(@"Open Settings") target:self action:@selector(openAccess:)];
    NSView *accessRow = [SettingsKit rowWithTitle:L(@"Accessibility access") subtitle:@" " control:_accessButton];
    _accessStatus = [self subtitleLabelIn:accessRow];

    NSButton *clear = [NSButton buttonWithTitle:L(@"Clear History…") target:self action:@selector(clearHistory:)];
    NSButton *reveal = [NSButton buttonWithTitle:L(@"Show in Finder") target:self action:@selector(revealFolder:)];

    NSArray<NSView *> *views = @[
        [SettingsKit headerWithTitle:@"Clipline" subtitle:L(@"Clipboard history for your Mac")],

        [SettingsKit sectionTitle:L(@"General") symbol:@"gearshape.fill" color:[NSColor systemGrayColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Language") subtitle:nil control:[AppLanguage popUpButton]],
            [SettingsKit rowWithTitle:L(@"Launch at login") subtitle:nil control:_launchAtLogin],
            [SettingsKit rowWithTitle:L(@"Check for updates automatically") subtitle:nil control:_checkUpdates],
            [SettingsKit rowWithTitle:[NSString stringWithFormat:L(@"Version %@"), version] subtitle:nil control:checkNow],
        ]],

        [SettingsKit sectionTitle:L(@"History") symbol:@"list.clipboard.fill" color:[NSColor systemBlueColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Open history") subtitle:L(@"Works in every app.") control:_shortcut],
            [SettingsKit rowWithTitle:L(@"Keep") subtitle:L(@"Pinned items are kept on top of this.") control:_limit],
            [SettingsKit rowWithTitle:L(@"Paste into the app you're using")
                             subtitle:L(@"Off: choosing an item only copies it, and you press ⌘V yourself.")
                              control:_pasteDirectly],
            accessRow,
            [SettingsKit rowWithTitle:L(@"Pause recording") subtitle:L(@"New copies aren't saved while this is on.") control:_paused],
        ]],

        [SettingsKit sectionTitle:L(@"Privacy") symbol:@"lock.fill" color:[NSColor systemGreenColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Passwords are never saved.")
                             subtitle:L(@"Copies from password managers, and copies apps mark as secret, are skipped.")
                              control:nil],
            [SettingsKit rowWithTitle:L(@"Your history stays on this Mac.")
                             subtitle:L(@"It is saved in your Library folder, readable only by you. Clipline sends nothing anywhere.")
                              control:reveal],
            [SettingsKit rowWithTitle:L(@"Clear the history") subtitle:L(@"Pinned items are kept.") control:clear],
        ]],

        [SettingsKit sectionTitle:L(@"How to Use") symbol:@"keyboard" color:[NSColor systemPurpleColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Type to search, ↑ ↓ to choose, ↩ to paste.") subtitle:nil control:[SettingsKit keycaps:@[@"↩"]]],
            [SettingsKit rowWithTitle:L(@"Paste one of the first nine items") subtitle:nil control:[SettingsKit keycaps:@[@"⌘", @"1…9"]]],
            [SettingsKit rowWithTitle:L(@"Copy without pasting") subtitle:nil control:[SettingsKit keycaps:@[@"⌘", @"↩"]]],
            [SettingsKit rowWithTitle:L(@"Pin or unpin") subtitle:L(@"Pinned items stay on top and are never removed by the limit.") control:[SettingsKit keycaps:@[@"⌘", @"P"]]],
            [SettingsKit rowWithTitle:L(@"Delete an item") subtitle:nil control:[SettingsKit keycaps:@[@"⌘", @"⌫"]]],
        ]],
    ];
    [SettingsKit installForm:[SettingsKit formWithViews:views width:540] inWindow:self.window];
}

/// The secondary text field SettingsKit put in a row, so it can be changed later.
- (NSTextField *)subtitleLabelIn:(NSView *)row {
    NSMutableArray<NSTextField *> *labels = [NSMutableArray array];
    NSMutableArray<NSView *> *queue = [NSMutableArray arrayWithObject:row];
    while (queue.count) {
        NSView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if ([v isKindOfClass:NSTextField.class] && !((NSTextField *)v).isEditable) [labels addObject:(NSTextField *)v];
        [queue addObjectsFromArray:v.subviews];
    }
    for (NSTextField *f in labels) if ([f.stringValue isEqualToString:@" "]) return f;
    return labels.lastObject;
}

- (void)refresh {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    _launchAtLogin.state = [SMAppService mainAppService].status == SMAppServiceStatusEnabled;
    _checkUpdates.state = [ud boolForKey:CliplineCheckForUpdatesKey];
    _pasteDirectly.state = [ud boolForKey:CliplinePasteDirectlyKey];
    _paused.state = [ud boolForKey:CliplinePausedKey];
    NSInteger i = [ud integerForKey:CliplineShortcutKey];
    [_shortcut selectItemAtIndex:(i >= 0 && i < _shortcut.numberOfItems) ? i : 0];
    [_limit selectItemWithTag:[ud integerForKey:CliplineLimitKey]];
    if (_limit.indexOfSelectedItem < 0) [_limit selectItemWithTag:200];

    BOOL trusted = [Paster isTrusted];
    _accessStatus.stringValue = trusted ? L(@"Allowed: Clipline can paste for you.")
                                        : L(@"Not allowed yet: items are only copied.");
    _accessStatus.textColor = trusted ? NSColor.secondaryLabelColor : NSColor.systemOrangeColor;
    _accessButton.hidden = trusted;
}

- (void)showWindow:(id)sender {
    [self refresh];
    if (!self.window.isVisible) [self.window center];
    [NSApp activateIgnoringOtherApps:YES];
    [super showWindow:sender];
    [self.window makeKeyAndOrderFront:nil];
}

- (void)windowDidBecomeKey:(NSNotification *)notification { [self refresh]; }

- (void)changed {
    [[NSNotificationCenter defaultCenter] postNotificationName:CliplinePrefsDidChangeNotification object:nil];
}

- (void)toggleLogin:(NSSwitch *)sender {
    SMAppService *svc = [SMAppService mainAppService];
    NSError *err = nil;
    if (sender.state == NSControlStateValueOn) [svc registerAndReturnError:&err];
    else [svc unregisterAndReturnError:&err];
    if (err) NSBeep();
    [self refresh];
}

- (void)toggleUpdates:(NSSwitch *)sender {
    [[NSUserDefaults standardUserDefaults] setBool:sender.state == NSControlStateValueOn forKey:CliplineCheckForUpdatesKey];
}

- (void)togglePaste:(NSSwitch *)sender {
    [[NSUserDefaults standardUserDefaults] setBool:sender.state == NSControlStateValueOn forKey:CliplinePasteDirectlyKey];
}

- (void)togglePaused:(NSSwitch *)sender {
    [[NSUserDefaults standardUserDefaults] setBool:sender.state == NSControlStateValueOn forKey:CliplinePausedKey];
    [self changed];
}

- (void)chooseShortcut:(NSPopUpButton *)sender {
    [[NSUserDefaults standardUserDefaults] setInteger:sender.indexOfSelectedItem forKey:CliplineShortcutKey];
    [self changed];
}

- (void)chooseLimit:(NSPopUpButton *)sender {
    [[NSUserDefaults standardUserDefaults] setInteger:sender.selectedTag forKey:CliplineLimitKey];
    [self changed];
}

- (void)openAccess:(id)sender {
    [Paster askForAccess];
    [Paster openAccessibilitySettings];
}

- (void)revealFolder:(id)sender {
    [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[[ClipStore shared].folderURL]];
}

- (void)clearHistory:(id)sender {
    NSAlert *a = [NSAlert new];
    a.messageText = L(@"Clear the clipboard history?");
    a.informativeText = L(@"Every item except pinned ones is removed. This can't be undone.");
    [a addButtonWithTitle:L(@"Clear")];
    [a addButtonWithTitle:L(@"Cancel")];
    a.buttons.firstObject.hasDestructiveAction = YES;
    [a beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse r) {
        if (r == NSAlertFirstButtonReturn) [[ClipStore shared] clearUnpinned];
    }];
}

- (void)checkNow:(id)sender { if (self.onCheckForUpdates) self.onCheckForUpdates(); }

@end
