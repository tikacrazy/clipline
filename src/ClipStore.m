#import "ClipStore.h"
#import <CommonCrypto/CommonDigest.h>

NSNotificationName const ClipStoreDidChangeNotification = @"ClipStoreDidChange";

static const NSUInteger kMaxTextLength = 500000;        // longer text is cut (500k characters)
static const NSUInteger kMaxImageBytes = 40 * 1024 * 1024; // bigger images aren't kept

#pragma mark - ClipItem

@implementation ClipItem

- (NSArray<NSString *> *)paths {
    if (self.kind != ClipKindFiles || self.text.length == 0) return @[];
    return [self.text componentsSeparatedByString:@"\n"];
}

- (NSString *)title {
    switch (self.kind) {
        case ClipKindImage:
            return [NSString stringWithFormat:@"%.0f × %.0f", self.imageSize.width, self.imageSize.height];
        case ClipKindFiles: {
            NSArray *names = [self.paths valueForKey:@"lastPathComponent"];
            return [names componentsJoinedByString:@", "];
        }
        case ClipKindText: {
            // The first lines, squeezed onto one line.
            NSString *head = self.text.length > 400 ? [self.text substringToIndex:400] : self.text;
            NSArray *parts = [head componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            parts = [parts filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"length > 0"]];
            return [parts componentsJoinedByString:@" "];
        }
    }
    return @"";
}

- (NSDictionary *)plist {
    NSMutableDictionary *d = [@{
        @"id": self.identifier,
        @"kind": @(self.kind),
        @"text": self.text ?: @"",
        @"date": @(self.date.timeIntervalSince1970),
        @"pinned": @(self.pinned),
    } mutableCopy];
    if (self.imageName) {
        d[@"image"] = self.imageName;
        d[@"w"] = @(self.imageSize.width);
        d[@"h"] = @(self.imageSize.height);
    }
    if (self.appBundleID) d[@"app"] = self.appBundleID;
    if (self.appName) d[@"appName"] = self.appName;
    return d;
}

+ (nullable instancetype)itemWithPlist:(NSDictionary *)d {
    if (![d isKindOfClass:NSDictionary.class] || ![d[@"id"] isKindOfClass:NSString.class]) return nil;
    ClipItem *i = [ClipItem new];
    i.identifier = d[@"id"];
    i.kind = [d[@"kind"] integerValue];
    i.text = [d[@"text"] isKindOfClass:NSString.class] ? d[@"text"] : @"";
    i.date = [NSDate dateWithTimeIntervalSince1970:[d[@"date"] doubleValue]];
    i.pinned = [d[@"pinned"] boolValue];
    if ([d[@"image"] isKindOfClass:NSString.class]) {
        i.imageName = d[@"image"];
        i.imageSize = NSMakeSize([d[@"w"] doubleValue], [d[@"h"] doubleValue]);
    }
    if ([d[@"app"] isKindOfClass:NSString.class]) i.appBundleID = d[@"app"];
    if ([d[@"appName"] isKindOfClass:NSString.class]) i.appName = d[@"appName"];
    if (i.kind == ClipKindImage && !i.imageName) return nil;
    return i;
}

@end

#pragma mark - ClipStore

@implementation ClipStore {
    NSMutableArray<ClipItem *> *_items;
    NSInteger _changeCount;
    NSTimer *_timer;
    BOOL _saveScheduled;
    NSCache<NSString *, NSImage *> *_images;
}

+ (instancetype)shared {
    static ClipStore *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [ClipStore new]; });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _items = [NSMutableArray array];
        _limit = 200;
        _images = [NSCache new];
        _images.countLimit = 60;
    }
    return self;
}

- (NSArray<ClipItem *> *)items { return [_items copy]; }

- (NSArray<ClipItem *> *)sortedItems {
    NSMutableArray *pinned = [NSMutableArray array], *rest = [NSMutableArray array];
    for (ClipItem *i in _items) [(i.pinned ? pinned : rest) addObject:i];
    [pinned addObjectsFromArray:rest];
    return pinned;
}

#pragma mark Files

- (NSURL *)folderURL {
    NSURL *support = [[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask] firstObject];
    return [support URLByAppendingPathComponent:@"Clipline" isDirectory:YES];
}

- (NSURL *)imagesURL { return [[self folderURL] URLByAppendingPathComponent:@"Images" isDirectory:YES]; }
- (NSURL *)historyURL { return [[self folderURL] URLByAppendingPathComponent:@"History.json"]; }

- (void)ensureFolders {
    // Only this user may read the history: it can hold anything that was copied.
    NSDictionary *attrs = @{NSFilePosixPermissions: @0700};
    [NSFileManager.defaultManager createDirectoryAtURL:[self imagesURL] withIntermediateDirectories:YES attributes:attrs error:nil];
    [NSFileManager.defaultManager setAttributes:attrs ofItemAtPath:[self folderURL].path error:nil];
}

- (void)load {
    NSData *data = [NSData dataWithContentsOfURL:[self historyURL]];
    if (!data) return;
    NSArray *list = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![list isKindOfClass:NSArray.class]) return;
    for (NSDictionary *d in list) {
        ClipItem *i = [ClipItem itemWithPlist:d];
        if (i) [_items addObject:i];
    }
    [_items sortUsingComparator:^NSComparisonResult(ClipItem *a, ClipItem *b) { return [b.date compare:a.date]; }];
}

- (void)scheduleSave {
    [[NSNotificationCenter defaultCenter] postNotificationName:ClipStoreDidChangeNotification object:self];
    if (_saveScheduled) return;
    _saveScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self->_saveScheduled = NO;
        [self save];
    });
}

- (void)save {
    [self ensureFolders];
    NSMutableArray *list = [NSMutableArray array];
    for (ClipItem *i in _items) [list addObject:[i plist]];
    NSData *data = [NSJSONSerialization dataWithJSONObject:list options:0 error:nil];
    [data writeToURL:[self historyURL] options:NSDataWritingAtomic error:nil];
    [NSFileManager.defaultManager setAttributes:@{NSFilePosixPermissions: @0600} ofItemAtPath:[self historyURL].path error:nil];
    [self removeUnusedImages];
}

- (void)removeUnusedImages {
    NSMutableSet *used = [NSMutableSet set];
    for (ClipItem *i in _items) if (i.imageName) [used addObject:i.imageName];
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:[self imagesURL].path error:nil];
    for (NSString *f in files) {
        if (![used containsObject:f]) {
            [NSFileManager.defaultManager removeItemAtURL:[[self imagesURL] URLByAppendingPathComponent:f] error:nil];
        }
    }
}

#pragma mark Watching the clipboard

- (void)start {
    [self ensureFolders];
    [self load];
    _changeCount = NSPasteboard.generalPasteboard.changeCount;
    // The clipboard has no change notification; checking its counter is cheap.
    _timer = [NSTimer timerWithTimeInterval:0.5 target:self selector:@selector(poll) userInfo:nil repeats:YES];
    _timer.tolerance = 0.2;
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
}

- (void)poll {
    NSPasteboard *pb = NSPasteboard.generalPasteboard;
    NSInteger count = pb.changeCount;
    if (count == _changeCount) return;
    _changeCount = count;
    if (self.paused) return;
    [self record:pb];
}

/// Copies apps mark as secret or temporary (nspasteboard.org), and copies from password apps.
- (BOOL)shouldIgnore:(NSPasteboard *)pb app:(NSRunningApplication *)app {
    NSSet *skip = [NSSet setWithArray:@[
        @"org.nspasteboard.ConcealedType", @"org.nspasteboard.TransientType", @"org.nspasteboard.AutoGeneratedType",
        @"com.agilebits.onepassword", @"de.petermaurer.TransientPasteboardType",
    ]];
    for (NSString *t in pb.types) if ([skip containsObject:t]) return YES;
    NSSet *passwordApps = [NSSet setWithArray:@[
        @"com.apple.keychainaccess", @"com.apple.Passwords", @"com.1password.1password", @"com.agilebits.onepassword7",
        @"com.bitwarden.desktop", @"com.lastpass.LastPass", @"com.dashlane.dashlanephonefinal", @"in.sinew.Enpass-Desktop",
        @"com.keepassxc.keepassxc", @"org.keepassxc.keepassxc", @"com.nordpass.macos.NordPass", @"me.proton.pass.electron",
    ]];
    return app.bundleIdentifier && [passwordApps containsObject:app.bundleIdentifier];
}

- (void)record:(NSPasteboard *)pb {
    NSRunningApplication *app = NSWorkspace.sharedWorkspace.frontmostApplication;
    if ([self shouldIgnore:pb app:app]) return;

    ClipItem *item = [ClipItem new];
    item.identifier = NSUUID.UUID.UUIDString;
    item.date = [NSDate date];
    item.appBundleID = app.bundleIdentifier;
    item.appName = app.localizedName;

    NSArray<NSURL *> *urls = [pb readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}];
    NSString *string = [pb stringForType:NSPasteboardTypeString];
    if (urls.count) {
        item.kind = ClipKindFiles;
        item.text = [[urls valueForKey:@"path"] componentsJoinedByString:@"\n"];
    } else if (string.length && [string stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) {
        item.kind = ClipKindText;
        item.text = string.length > kMaxTextLength ? [string substringToIndex:kMaxTextLength] : string;
    } else if ([pb canReadObjectForClasses:@[NSImage.class] options:nil]) {
        if (![self storeImageFrom:pb into:item]) return;
    } else {
        return; // nothing we keep (for example a color or a private app format)
    }
    [self addItem:item];
}

- (BOOL)storeImageFrom:(NSPasteboard *)pb into:(ClipItem *)item {
    NSData *png = [pb dataForType:NSPasteboardTypePNG];
    NSBitmapImageRep *rep = png ? [NSBitmapImageRep imageRepWithData:png] : nil;
    if (!rep) {
        NSData *tiff = [pb dataForType:NSPasteboardTypeTIFF];
        if (!tiff) {
            NSImage *img = [[pb readObjectsForClasses:@[NSImage.class] options:nil] firstObject];
            tiff = img.TIFFRepresentation;
        }
        if (!tiff || tiff.length > kMaxImageBytes * 3) return NO;
        rep = [NSBitmapImageRep imageRepWithData:tiff];
        png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    }
    if (!rep || !png || png.length > kMaxImageBytes) return NO;

    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(png.bytes, (CC_LONG)png.length, digest);
    NSMutableString *name = [NSMutableString string];
    for (int i = 0; i < 16; i++) [name appendFormat:@"%02x", digest[i]];
    [name appendString:@".png"];

    [self ensureFolders];
    NSURL *url = [[self imagesURL] URLByAppendingPathComponent:name];
    if (![NSFileManager.defaultManager fileExistsAtPath:url.path]) {
        if (![png writeToURL:url options:NSDataWritingAtomic error:nil]) return NO;
    }
    item.kind = ClipKindImage;
    item.text = @"";
    item.imageName = name;
    item.imageSize = NSMakeSize(rep.pixelsWide, rep.pixelsHigh);
    return YES;
}

- (BOOL)item:(ClipItem *)a sameAs:(ClipItem *)b {
    if (a.kind != b.kind) return NO;
    if (a.kind == ClipKindImage) return [a.imageName isEqualToString:b.imageName];
    return [a.text isEqualToString:b.text];
}

- (void)addItem:(ClipItem *)item {
    // Copying something again moves it to the top instead of adding it twice.
    for (ClipItem *old in [_items copy]) {
        if ([self item:old sameAs:item]) {
            item.identifier = old.identifier;
            item.pinned = old.pinned;
            [_items removeObject:old];
        }
    }
    [_items insertObject:item atIndex:0];
    [self trim];
    [self scheduleSave];
}

- (void)trim {
    NSInteger unpinned = 0;
    for (ClipItem *i in [_items copy]) {
        if (i.pinned) continue;
        if (++unpinned > MAX(1, self.limit)) [_items removeObject:i];
    }
}

- (void)setLimit:(NSInteger)limit {
    _limit = limit;
    [self trim];
    [self scheduleSave];
}

#pragma mark Actions

- (void)copyItemToPasteboard:(ClipItem *)item {
    NSPasteboard *pb = NSPasteboard.generalPasteboard;
    [pb clearContents];
    switch (item.kind) {
        case ClipKindText:
            [pb setString:item.text forType:NSPasteboardTypeString];
            break;
        case ClipKindFiles: {
            NSMutableArray *urls = [NSMutableArray array];
            for (NSString *p in item.paths) [urls addObject:[NSURL fileURLWithPath:p]];
            [pb writeObjects:urls];
            break;
        }
        case ClipKindImage: {
            NSData *png = [NSData dataWithContentsOfURL:[[self imagesURL] URLByAppendingPathComponent:item.imageName]];
            NSBitmapImageRep *rep = png ? [NSBitmapImageRep imageRepWithData:png] : nil;
            if (png) [pb setData:png forType:NSPasteboardTypePNG];
            NSData *tiff = rep.TIFFRepresentation;
            if (tiff) [pb setData:tiff forType:NSPasteboardTypeTIFF];
            break;
        }
    }
    // Our own change: not recorded again, but the item becomes the newest.
    _changeCount = pb.changeCount;
    item.date = [NSDate date];
    [_items removeObject:item];
    [_items insertObject:item atIndex:0];
    [self scheduleSave];
}

- (void)removeItem:(ClipItem *)item {
    [_items removeObject:item];
    [self scheduleSave];
}

- (void)togglePin:(ClipItem *)item {
    item.pinned = !item.pinned;
    [self trim];
    [self scheduleSave];
}

- (void)clearUnpinned {
    [_items filterUsingPredicate:[NSPredicate predicateWithFormat:@"pinned == YES"]];
    [self scheduleSave];
}

- (nullable NSImage *)imageForItem:(ClipItem *)item {
    if (!item.imageName) return nil;
    NSImage *img = [_images objectForKey:item.imageName];
    if (!img) {
        img = [[NSImage alloc] initWithContentsOfURL:[[self imagesURL] URLByAppendingPathComponent:item.imageName]];
        if (img) [_images setObject:img forKey:item.imageName];
    }
    return img;
}

@end
