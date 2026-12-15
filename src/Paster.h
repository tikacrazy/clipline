#import <Cocoa/Cocoa.h>

/// Pastes into the app in front by pressing ⌘V for the user.
/// macOS only allows this for apps the user has allowed under Privacy & Security → Accessibility.
@interface Paster : NSObject

/// Whether Clipline may press ⌘V.
+ (BOOL)isTrusted;
/// Shows macOS's own prompt that leads to the Accessibility settings.
+ (void)askForAccess;
/// Opens Privacy & Security → Accessibility in System Settings.
+ (void)openAccessibilitySettings;
/// Presses ⌘V once the app in front has the keyboard again.
+ (void)pasteSoon;

@end
