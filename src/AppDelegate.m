#import "AppDelegate.h"
#import "ClipStore.h"
#import "HistoryPanel.h"
#import "HotkeyManager.h"
#import "Localization.h"
#import "Paster.h"
#import "Prefs.h"
#import "SettingsWindowController.h"
#import "UpdateChecker.h"
#import <ServiceManagement/ServiceManagement.h>
#import <os/log.h>

#define CLLog(fmt, ...) os_log(OS_LOG_DEFAULT, "%{public}s", [[NSString stringWithFormat:(fmt), ##__VA_ARGS__] UTF8String])

static NSString * const kDidSetupLoginKey = @"CliplineDidSetupLoginItem";
static const NSInteger kMenuItems = 10;

@interface AppDelegate () <NSMenuDelegate> {
    NSStatusItem *_statusItem;
    NSMenu *_menu;
    UpdateChecker *_updateChecker;
    BOOL _explainedAccess; // asked about Accessibility since launch
}
@end

@implementation AppDelegate

#pragma mark - Lifecycle

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    pid_t myPid = getpid();
    for (NSRunningApplication *other in [NSRunningApplication runningApplicationsWithBundleIdentifier:[NSBundle mainBundle].bundleIdentifier]) {
        if (other.processIdentifier != myPid && !other.isTerminated) { [NSApp terminate:nil]; return; }
    }

    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud registerDefaults:@{
        CliplineCheckForUpdatesKey: @YES,
        CliplinePasteDirectlyKey: @YES,
        CliplineLimitKey: @200,
        CliplineShortcutKey: @0,
    }];

    ClipStore *store = [ClipStore shared];
    store.limit = [ud integerForKey:CliplineLimitKey];
    store.paused = [ud boolForKey:CliplinePausedKey];
    [store start];

    _statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    _statusItem.autosaveName = @"clipline";
    NSImage *img = [NSImage imageWithSystemSymbolName:@"list.clipboard" accessibilityDescription:@"Clipline"];
    img.template = YES;
    _statusItem.button.image = img;
    _menu = [[NSMenu alloc] init];
    _menu.delegate = self;
    _statusItem.menu = _menu;
    [self updateStatusItem];

    __weak AppDelegate *weakSelf = self;
    [HistoryPanel shared].onChoose = ^(ClipItem *item, BOOL paste) { [weakSelf useItem:item paste:paste]; };

    [self setupLoginItemOnFirstRun];
    [self registerShortcut];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(prefsChanged)
                                                 name:CliplinePrefsDidChangeNotification object:nil];

    // For development and screenshots: open Clipline.app --args -CliplineShowOnLaunch history (or settings)
    NSString *showOnLaunch = [[NSUserDefaults standardUserDefaults] stringForKey:@"CliplineShowOnLaunch"];
    if (showOnLaunch) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if ([showOnLaunch isEqualToString:@"settings"]) [weakSelf onSettings:nil];
            else [[HistoryPanel shared] showPanel];
        });
    }

    _updateChecker = [[UpdateChecker alloc] initWithRepository:@"tikacrazy/clipline" defaultsPrefix:@"Clipline"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        AppDelegate *s = weakSelf;
        if (s && [[NSUserDefaults standardUserDefaults] boolForKey:CliplineCheckForUpdatesKey]) [s->_updateChecker checkInBackgroundIfDue];
    });
}

- (void)prefsChanged {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    ClipStore *store = [ClipStore shared];
    if (store.limit != [ud integerForKey:CliplineLimitKey]) store.limit = [ud integerForKey:CliplineLimitKey];
    store.paused = [ud boolForKey:CliplinePausedKey];
    [self registerShortcut];
    [self updateStatusItem];
}

- (void)registerShortcut {
    HotkeyManager *hk = [HotkeyManager shared];
    [hk unregisterAll];
    CliplineShortcut s = CliplineCurrentShortcut();
    if (![hk registerKeyCode:s.keyCode modifiers:s.modifiers handler:^{ [[HistoryPanel shared] toggle]; }]) {
        CLLog(@"The shortcut %@ is taken by another app", CliplineShortcutText(s));
    }
}

- (void)updateStatusItem {
    BOOL paused = [ClipStore shared].paused;
    _statusItem.button.appearsDisabled = paused;
    _statusItem.button.toolTip = paused ? L(@"Clipline: recording is paused")
        : [NSString stringWithFormat:L(@"Clipline: clipboard history (%@)"), CliplineShortcutText(CliplineCurrentShortcut())];
}

#pragma mark - Using an item

- (void)useItem:(ClipItem *)item paste:(BOOL)paste {
    [[ClipStore shared] copyItemToPasteboard:item];
    if (!paste || ![[NSUserDefaults standardUserDefaults] boolForKey:CliplinePasteDirectlyKey]) return;
    if ([Paster isTrusted]) [Paster pasteSoon];
    else [self explainAccess];
}

/// Without Accessibility access the item is only copied. Say so once per launch, with a way to allow it.
- (void)explainAccess {
    if (_explainedAccess) return;
    _explainedAccess = YES;
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *a = [NSAlert new];
    a.messageText = L(@"Allow Clipline to paste for you?");
    a.informativeText = L(@"The item is on the clipboard: press ⌘V to paste it.\n\nTo paste with one click or ↩, allow Clipline under Privacy & Security → Accessibility. Clipline only uses this to press ⌘V for you.");
    [a addButtonWithTitle:L(@"Open Accessibility Settings")];
    [a addButtonWithTitle:L(@"Not Now")];
    if ([a runModal] == NSAlertFirstButtonReturn) {
        [Paster askForAccess];
        [Paster openAccessibilitySettings];
    }
}

#pragma mark - Menu

- (void)menuNeedsUpdate:(NSMenu *)menu {
    [menu removeAllItems];
    ClipStore *store = [ClipStore shared];

    CliplineShortcut s = CliplineCurrentShortcut();
    NSMenuItem *show = [[NSMenuItem alloc] initWithTitle:L(@"Show Clipboard History") action:@selector(onShowHistory:) keyEquivalent:@""];
    show.target = self;
    show.toolTip = CliplineShortcutText(s);
    NSString *key = [[HotkeyManager displayStringForKeyCode:s.keyCode modifiers:0] lowercaseString];
    if (key.length == 1) { show.keyEquivalent = key; show.keyEquivalentModifierMask = s.modifiers; }
    [menu addItem:show];
    [menu addItem:[NSMenuItem separatorItem]];

    NSArray<ClipItem *> *items = store.sortedItems;
    if (items.count == 0) {
        [menu addItem:[self disabledItem:L(@"Nothing copied yet")]];
    }
    NSInteger n = 0;
    for (ClipItem *item in items) {
        if (n++ >= kMenuItems) break;
        NSString *title = item.title;
        if (title.length > 52) title = [[title substringToIndex:50] stringByAppendingString:@"…"];
        if (title.length == 0) title = @" ";
        NSMenuItem *mi = [[NSMenuItem alloc] initWithTitle:title action:@selector(onPickItem:) keyEquivalent:@""];
        mi.target = self;
        mi.representedObject = item;
        mi.image = [self menuIconForItem:item];
        if (item.pinned) mi.state = NSControlStateValueOn;
        mi.onStateImage = [NSImage imageWithSystemSymbolName:@"pin.fill" accessibilityDescription:L(@"Pinned")];
        [menu addItem:mi];
    }
    if ((NSInteger)items.count > kMenuItems) {
        NSMenuItem *more = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:L(@"All %lu Items…"), (unsigned long)items.count]
                                                      action:@selector(onShowHistory:) keyEquivalent:@""];
        more.target = self;
        [menu addItem:more];
    }
    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *pause = [[NSMenuItem alloc] initWithTitle:L(@"Pause Recording") action:@selector(onTogglePause:) keyEquivalent:@""];
    pause.target = self;
    pause.state = store.paused ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:pause];
    NSMenuItem *clear = [[NSMenuItem alloc] initWithTitle:L(@"Clear History…") action:@selector(onClear:) keyEquivalent:@""];
    clear.target = self;
    [menu addItem:clear];
    [menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *login = [[NSMenuItem alloc] initWithTitle:L(@"Launch at Login") action:@selector(onToggleLogin:) keyEquivalent:@""];
    login.target = self;
    login.state = [SMAppService mainAppService].status == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:login];
    NSMenuItem *settings = [[NSMenuItem alloc] initWithTitle:L(@"Settings…") action:@selector(onSettings:) keyEquivalent:@","];
    settings.target = self;
    [menu addItem:settings];
    NSMenuItem *updates = [[NSMenuItem alloc] initWithTitle:L(@"Check for Updates…") action:@selector(onCheckForUpdates:) keyEquivalent:@""];
    updates.target = self;
    [menu addItem:updates];
    NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:L(@"About Clipline") action:@selector(onAbout:) keyEquivalent:@""];
    about.target = self;
    [menu addItem:about];
    [menu addItem:[NSMenuItem separatorItem]];
    [menu addItem:[[NSMenuItem alloc] initWithTitle:L(@"Quit Clipline") action:@selector(terminate:) keyEquivalent:@"q"]];
}

- (NSMenuItem *)disabledItem:(NSString *)title {
    NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:title action:nil keyEquivalent:@""];
    i.enabled = NO;
    return i;
}

- (NSImage *)menuIconForItem:(ClipItem *)item {
    NSImage *src = nil;
    if (item.kind == ClipKindImage) src = [[ClipStore shared] imageForItem:item];
    else if (item.kind == ClipKindFiles && item.paths.count) src = [NSWorkspace.sharedWorkspace iconForFile:item.paths.firstObject];
    else if (item.appBundleID) {
        NSURL *url = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:item.appBundleID];
        if (url) src = [NSWorkspace.sharedWorkspace iconForFile:url.path];
    }
    if (!src) return [NSImage imageWithSystemSymbolName:@"doc.text" accessibilityDescription:nil];
    NSImage *small = [NSImage imageWithSize:NSMakeSize(16, 16) flipped:NO drawingHandler:^BOOL(NSRect r) {
        [src drawInRect:r fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        return YES;
    }];
    return small;
}

- (void)onShowHistory:(id)sender {
    // Let the menu close first, so the panel can take the keyboard.
    dispatch_async(dispatch_get_main_queue(), ^{ [[HistoryPanel shared] showPanel]; });
}

- (void)onPickItem:(NSMenuItem *)sender {
    [self useItem:sender.representedObject paste:YES];
}

- (void)onTogglePause:(id)sender {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setBool:![ud boolForKey:CliplinePausedKey] forKey:CliplinePausedKey];
    [self prefsChanged];
}

- (void)onClear:(id)sender {
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *a = [NSAlert new];
    a.messageText = L(@"Clear the clipboard history?");
    a.informativeText = L(@"Every item except pinned ones is removed. This can't be undone.");
    [a addButtonWithTitle:L(@"Clear")];
    [a addButtonWithTitle:L(@"Cancel")];
    a.buttons.firstObject.hasDestructiveAction = YES;
    if ([a runModal] == NSAlertFirstButtonReturn) [[ClipStore shared] clearUnpinned];
}

#pragma mark - App

- (void)onSettings:(id)sender {
    SettingsWindowController *c = [SettingsWindowController sharedController];
    __weak AppDelegate *weakSelf = self;
    c.onCheckForUpdates = ^{ [weakSelf onCheckForUpdates:nil]; };
    [c showWindow:nil];
}

- (void)onCheckForUpdates:(id)sender {
    [NSApp activateIgnoringOtherApps:YES];
    [_updateChecker checkNow];
}

- (void)onAbout:(id)sender {
    [NSApp activateIgnoringOtherApps:YES];
    NSString *text = L(@"Clipboard history for your Mac.\nFree and open source (MIT).\ngithub.com/tikacrazy/clipline");
    NSAttributedString *credits = [[NSAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName: [NSFont systemFontOfSize:11],
        NSForegroundColorAttributeName: [NSColor secondaryLabelColor],
    }];
    [NSApp orderFrontStandardAboutPanelWithOptions:@{NSAboutPanelOptionCredits: credits}];
}

- (void)setupLoginItemOnFirstRun {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    if ([ud boolForKey:kDidSetupLoginKey]) return;
    NSError *e = nil;
    if ([[SMAppService mainAppService] registerAndReturnError:&e]) [ud setBool:YES forKey:kDidSetupLoginKey];
    else CLLog(@"Registering the login item failed: %@", e);
}

- (void)onToggleLogin:(NSMenuItem *)sender {
    SMAppService *svc = [SMAppService mainAppService];
    NSError *e = nil;
    if (svc.status == SMAppServiceStatusEnabled) [svc unregisterAndReturnError:&e];
    else [svc registerAndReturnError:&e];
    if (e) CLLog(@"Changing the login item failed: %@", e);
}

@end
