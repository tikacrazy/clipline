#import <Cocoa/Cocoa.h>
#import "ClipStore.h"

NS_ASSUME_NONNULL_BEGIN

/// The history window that opens with the shortcut, in the middle of the screen with the pointer.
/// It takes the keyboard without making Clipline the active app, so the app you were using stays
/// in front and receives the paste.
@interface HistoryPanel : NSPanel

+ (instancetype)shared;

/// paste: YES to paste into the app in front, NO to only put the item on the clipboard.
@property (nonatomic, copy, nullable) void (^onChoose)(ClipItem *item, BOOL paste);

- (void)toggle;
- (void)showPanel;
- (void)hidePanel;

@end

NS_ASSUME_NONNULL_END
