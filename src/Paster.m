#import "Paster.h"
#import <ApplicationServices/ApplicationServices.h>
#import <Carbon/Carbon.h>

@implementation Paster

+ (BOOL)isTrusted {
    return AXIsProcessTrusted();
}

+ (void)askForAccess {
    NSDictionary *options = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES};
    AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
}

+ (void)openAccessibilitySettings {
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"];
    [[NSWorkspace sharedWorkspace] openURL:url];
}

+ (void)pasteSoon {
    if (![self isTrusted]) return;
    // Give the panel or menu time to close, so the keys reach the app that was in front.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CGEventSourceRef source = CGEventSourceCreate(kCGEventSourceStateCombinedSessionState);
        CGEventRef down = CGEventCreateKeyboardEvent(source, kVK_ANSI_V, true);
        CGEventRef up = CGEventCreateKeyboardEvent(source, kVK_ANSI_V, false);
        CGEventSetFlags(down, kCGEventFlagMaskCommand);
        CGEventSetFlags(up, kCGEventFlagMaskCommand);
        CGEventPost(kCGAnnotatedSessionEventTap, down);
        CGEventPost(kCGAnnotatedSessionEventTap, up);
        CFRelease(down);
        CFRelease(up);
        if (source) CFRelease(source);
    });
}

@end
