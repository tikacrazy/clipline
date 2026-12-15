#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, ClipKind) {
    ClipKindText,
    ClipKindImage,
    ClipKindFiles,
};

/// One thing that was copied.
@interface ClipItem : NSObject
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic) ClipKind kind;
/// Text items: the text. File items: the paths, one per line. Image items: empty.
@property (nonatomic, copy) NSString *text;
/// Image items: the PNG's file name in the images folder (its SHA-256, so equal images are one item).
@property (nonatomic, copy, nullable) NSString *imageName;
@property (nonatomic) NSSize imageSize;
@property (nonatomic, strong) NSDate *date;
@property (nonatomic, copy, nullable) NSString *appBundleID;
@property (nonatomic, copy, nullable) NSString *appName;
@property (nonatomic) BOOL pinned;

/// One line to show in a list.
- (NSString *)title;
- (NSArray<NSString *> *)paths;
@end

extern NSNotificationName const ClipStoreDidChangeNotification;

/// Watches the clipboard and keeps the history, saved in ~/Library/Application Support/Clipline.
/// Nothing leaves this Mac.
@interface ClipStore : NSObject

+ (instancetype)shared;

/// Newest first, pinned items included where they fall by date.
@property (nonatomic, readonly) NSArray<ClipItem *> *items;
/// Pinned items first, then the rest, newest first: the order lists show.
@property (nonatomic, readonly) NSArray<ClipItem *> *sortedItems;
/// While paused, copies are not recorded.
@property (nonatomic) BOOL paused;
/// How many unpinned items to keep.
@property (nonatomic) NSInteger limit;

- (void)start;

/// Puts the item back on the clipboard (as the newest item) so it can be pasted.
- (void)copyItemToPasteboard:(ClipItem *)item;
- (void)removeItem:(ClipItem *)item;
- (void)togglePin:(ClipItem *)item;
/// Removes every item that isn't pinned.
- (void)clearUnpinned;

- (nullable NSImage *)imageForItem:(ClipItem *)item;
/// The folder the history is saved in.
- (NSURL *)folderURL;

@end

NS_ASSUME_NONNULL_END
