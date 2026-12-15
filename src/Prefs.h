#import <Cocoa/Cocoa.h>

// Settings, stored in Clipline's own defaults.
extern NSString * const CliplineCheckForUpdatesKey;   // BOOL
extern NSString * const CliplineShortcutKey;          // index into CliplineShortcuts()
extern NSString * const CliplineLimitKey;             // how many items to keep
extern NSString * const CliplinePasteDirectlyKey;     // BOOL: paste into the app in front
extern NSString * const CliplinePausedKey;            // BOOL: don't record copies
extern NSString * const CliplinePrefsDidChangeNotification;

/// A shortcut that opens the history.
typedef struct {
    UInt32 keyCode;
    NSEventModifierFlags modifiers;
} CliplineShortcut;

/// The shortcuts to choose from. The first is the default.
NSArray<NSValue *> *CliplineShortcuts(void);
CliplineShortcut CliplineCurrentShortcut(void);
NSString *CliplineShortcutText(CliplineShortcut s);
/// The history sizes to choose from.
NSArray<NSNumber *> *CliplineLimits(void);
