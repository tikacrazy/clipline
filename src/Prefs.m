#import "Prefs.h"
#import "HotkeyManager.h"
#import <Carbon/Carbon.h>

NSString * const CliplineCheckForUpdatesKey = @"CliplineCheckForUpdatesAutomatically";
NSString * const CliplineShortcutKey = @"CliplineShortcut";
NSString * const CliplineLimitKey = @"CliplineHistoryLimit";
NSString * const CliplinePasteDirectlyKey = @"CliplinePasteDirectly";
NSString * const CliplinePausedKey = @"CliplinePaused";
NSString * const CliplinePrefsDidChangeNotification = @"CliplinePrefsDidChange";

static NSValue *Box(UInt32 key, NSEventModifierFlags mods) {
    CliplineShortcut s = { key, mods };
    return [NSValue valueWithBytes:&s objCType:@encode(CliplineShortcut)];
}

NSArray<NSValue *> *CliplineShortcuts(void) {
    // ⌃⌥V first: ⇧⌘V is "Paste and Match Style" in many apps, so it isn't taken by default.
    return @[
        Box(kVK_ANSI_V, NSEventModifierFlagControl | NSEventModifierFlagOption),
        Box(kVK_ANSI_V, NSEventModifierFlagShift | NSEventModifierFlagCommand),
        Box(kVK_ANSI_V, NSEventModifierFlagOption | NSEventModifierFlagCommand),
        Box(kVK_ANSI_V, NSEventModifierFlagControl | NSEventModifierFlagCommand),
        Box(kVK_ANSI_C, NSEventModifierFlagShift | NSEventModifierFlagCommand),
    ];
}

CliplineShortcut CliplineCurrentShortcut(void) {
    NSArray<NSValue *> *all = CliplineShortcuts();
    NSInteger i = [[NSUserDefaults standardUserDefaults] integerForKey:CliplineShortcutKey];
    if (i < 0 || i >= (NSInteger)all.count) i = 0;
    CliplineShortcut s;
    [all[i] getValue:&s];
    return s;
}

NSString *CliplineShortcutText(CliplineShortcut s) {
    return [HotkeyManager displayStringForKeyCode:s.keyCode modifiers:s.modifiers];
}

NSArray<NSNumber *> *CliplineLimits(void) {
    return @[@50, @100, @200, @500, @1000];
}
