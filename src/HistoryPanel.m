#import "HistoryPanel.h"
#import "Localization.h"

static const CGFloat kWidth = 580;
static const CGFloat kHeight = 460;
static const CGFloat kRowHeight = 46;

#pragma mark - Row

@interface ClipRowView : NSTableCellView
@property (nonatomic, strong) NSImageView *icon;
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *detailLabel;
@property (nonatomic, strong) NSTextField *badge;
@property (nonatomic, strong) NSImageView *pin;
@end

@implementation ClipRowView

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _icon = [NSImageView new];
        _icon.imageScaling = NSImageScaleProportionallyUpOrDown;
        _icon.wantsLayer = YES;
        _icon.layer.cornerRadius = 5;
        _icon.layer.masksToBounds = YES;

        _titleLabel = [NSTextField labelWithString:@""];
        _titleLabel.font = [NSFont systemFontOfSize:13];
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _titleLabel.cell.usesSingleLineMode = YES;

        _detailLabel = [NSTextField labelWithString:@""];
        _detailLabel.font = [NSFont systemFontOfSize:11];
        _detailLabel.textColor = NSColor.secondaryLabelColor;
        _detailLabel.lineBreakMode = NSLineBreakByTruncatingTail;

        _badge = [NSTextField labelWithString:@""];
        _badge.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightMedium];
        _badge.textColor = NSColor.tertiaryLabelColor;
        _badge.alignment = NSTextAlignmentRight;

        _pin = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:@"pin.fill" accessibilityDescription:nil]];
        _pin.contentTintColor = NSColor.systemOrangeColor;

        for (NSView *v in @[_icon, _titleLabel, _detailLabel, _badge, _pin]) {
            v.translatesAutoresizingMaskIntoConstraints = NO;
            [self addSubview:v];
        }
        [NSLayoutConstraint activateConstraints:@[
            [_icon.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
            [_icon.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_icon.widthAnchor constraintEqualToConstant:30],
            [_icon.heightAnchor constraintEqualToConstant:30],

            [_titleLabel.leadingAnchor constraintEqualToAnchor:_icon.trailingAnchor constant:10],
            [_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_pin.leadingAnchor constant:-8],
            [_titleLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:6],
            [_detailLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
            [_detailLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_pin.leadingAnchor constant:-8],
            [_detailLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:1],

            [_badge.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],
            [_badge.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_badge.widthAnchor constraintEqualToConstant:30],
            [_pin.trailingAnchor constraintEqualToAnchor:_badge.leadingAnchor constant:-4],
            [_pin.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [_pin.widthAnchor constraintEqualToConstant:12],
        ]];
        [_titleLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
        [_detailLabel setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    }
    return self;
}

@end

/// Draws the selected row in the accent color even though the search field has the keyboard.
@interface ClipTableRowView : NSTableRowView
@end

@implementation ClipTableRowView
- (BOOL)isEmphasized { return YES; }
@end

#pragma mark - Panel

@interface HistoryPanel () <NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSWindowDelegate, NSMenuDelegate>
@end

@implementation HistoryPanel {
    NSSearchField *_search;
    NSTableView *_table;
    NSTextField *_empty;
    NSArray<ClipItem *> *_shown;
    NSCache<NSString *, NSImage *> *_appIcons;
    NSRelativeDateTimeFormatter *_relative;
}

+ (instancetype)shared {
    static HistoryPanel *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [[HistoryPanel alloc] init]; });
    return instance;
}

- (instancetype)init {
    self = [super initWithContentRect:NSMakeRect(0, 0, kWidth, kHeight)
                            styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                              backing:NSBackingStoreBuffered
                                defer:YES];
    if (self) {
        self.level = NSPopUpMenuWindowLevel;
        self.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary;
        self.opaque = NO;
        self.backgroundColor = NSColor.clearColor;
        self.hasShadow = YES;
        self.hidesOnDeactivate = NO;
        self.releasedWhenClosed = NO;
        self.delegate = self;
        _shown = @[];
        _appIcons = [NSCache new];
        _relative = [NSRelativeDateTimeFormatter new];
        _relative.unitsStyle = NSRelativeDateTimeFormatterUnitsStyleShort;
        NSString *lang = NSBundle.mainBundle.preferredLocalizations.firstObject;
        if (lang) _relative.locale = [NSLocale localeWithLocaleIdentifier:lang];
        [self buildUI];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(storeChanged)
                                                     name:ClipStoreDidChangeNotification object:nil];
    }
    return self;
}

- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return NO; }

- (void)buildUI {
    NSVisualEffectView *bg = [[NSVisualEffectView alloc] initWithFrame:NSMakeRect(0, 0, kWidth, kHeight)];
    bg.material = NSVisualEffectMaterialPopover;
    bg.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    bg.state = NSVisualEffectStateActive;
    bg.wantsLayer = YES;
    bg.layer.cornerRadius = 14;
    bg.layer.masksToBounds = YES;
    bg.layer.borderWidth = 0.5;
    bg.layer.borderColor = [NSColor colorWithWhite:0.5 alpha:0.35].CGColor;
    self.contentView = bg;

    _search = [NSSearchField new];
    _search.placeholderString = L(@"Search clipboard history");
    _search.font = [NSFont systemFontOfSize:15];
    _search.focusRingType = NSFocusRingTypeNone;
    _search.delegate = self;
    _search.sendsSearchStringImmediately = YES;

    _table = [NSTableView new];
    NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"clip"];
    col.resizingMask = NSTableColumnAutoresizingMask;
    [_table addTableColumn:col];
    _table.headerView = nil;
    _table.rowHeight = kRowHeight;
    _table.intercellSpacing = NSMakeSize(0, 2);
    _table.backgroundColor = NSColor.clearColor;
    _table.style = NSTableViewStyleInset;
    _table.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle;
    _table.dataSource = self;
    _table.delegate = self;
    _table.target = self;
    _table.action = @selector(rowClicked:);
    _table.refusesFirstResponder = YES;
    NSMenu *menu = [NSMenu new];
    menu.delegate = self;
    _table.menu = menu;

    NSScrollView *scroll = [NSScrollView new];
    scroll.documentView = _table;
    scroll.hasVerticalScroller = YES;
    scroll.drawsBackground = NO;
    scroll.autohidesScrollers = YES;

    _empty = [NSTextField labelWithString:@""];
    _empty.textColor = NSColor.secondaryLabelColor;
    _empty.alignment = NSTextAlignmentCenter;

    NSTextField *hints = [NSTextField labelWithString:L(@"↩ Paste   ⌘↩ Copy only   ⌘1–9 Paste item   ⌘P Pin   ⌘⌫ Delete   esc Close")];
    hints.font = [NSFont systemFontOfSize:11];
    hints.textColor = NSColor.tertiaryLabelColor;
    hints.alignment = NSTextAlignmentCenter;
    hints.lineBreakMode = NSLineBreakByTruncatingTail;

    NSBox *line = [NSBox new];
    line.boxType = NSBoxSeparator;

    for (NSView *v in @[_search, line, scroll, _empty, hints]) {
        v.translatesAutoresizingMaskIntoConstraints = NO;
        [bg addSubview:v];
    }
    [NSLayoutConstraint activateConstraints:@[
        [_search.topAnchor constraintEqualToAnchor:bg.topAnchor constant:14],
        [_search.leadingAnchor constraintEqualToAnchor:bg.leadingAnchor constant:14],
        [_search.trailingAnchor constraintEqualToAnchor:bg.trailingAnchor constant:-14],
        [_search.heightAnchor constraintEqualToConstant:30],
        [line.topAnchor constraintEqualToAnchor:_search.bottomAnchor constant:10],
        [line.leadingAnchor constraintEqualToAnchor:bg.leadingAnchor],
        [line.trailingAnchor constraintEqualToAnchor:bg.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:line.bottomAnchor constant:4],
        [scroll.leadingAnchor constraintEqualToAnchor:bg.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:bg.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:hints.topAnchor constant:-6],
        [hints.leadingAnchor constraintEqualToAnchor:bg.leadingAnchor constant:12],
        [hints.trailingAnchor constraintEqualToAnchor:bg.trailingAnchor constant:-12],
        [hints.bottomAnchor constraintEqualToAnchor:bg.bottomAnchor constant:-10],
        [_empty.centerXAnchor constraintEqualToAnchor:scroll.centerXAnchor],
        [_empty.centerYAnchor constraintEqualToAnchor:scroll.centerYAnchor],
    ]];
}

#pragma mark Showing

- (void)toggle {
    if (self.isVisible) [self hidePanel];
    else [self showPanel];
}

- (void)showPanel {
    NSPoint mouse = NSEvent.mouseLocation;
    NSScreen *screen = NSScreen.mainScreen;
    for (NSScreen *s in NSScreen.screens) if (NSMouseInRect(mouse, s.frame, NO)) screen = s;
    NSRect vis = screen.visibleFrame;
    NSRect frame = NSMakeRect(NSMidX(vis) - kWidth / 2, NSMaxY(vis) - vis.size.height * 0.22 - kHeight, kWidth, kHeight);
    [self setFrame:frame display:NO];

    _search.stringValue = @"";
    [self reload];
    [self makeKeyAndOrderFront:nil];
    [self makeFirstResponder:_search];
}

- (void)hidePanel {
    [self orderOut:nil];
}

- (void)windowDidResignKey:(NSNotification *)notification {
    [self hidePanel];
}

- (void)cancelOperation:(id)sender { [self hidePanel]; }

#pragma mark Data

- (void)storeChanged {
    if (self.isVisible) [self reload];
}

- (void)reload {
    NSString *q = [_search.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    NSArray<ClipItem *> *all = [ClipStore shared].sortedItems;
    if (q.length) {
        NSMutableArray *found = [NSMutableArray array];
        for (ClipItem *i in all) {
            NSStringCompareOptions o = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
            if ([i.text rangeOfString:q options:o].location != NSNotFound ||
                (i.appName && [i.appName rangeOfString:q options:o].location != NSNotFound)) [found addObject:i];
        }
        all = found;
    }
    ClipItem *selected = [self selectedItem];
    _shown = all;
    [_table reloadData];
    NSUInteger keep = selected ? [_shown indexOfObject:selected] : NSNotFound;
    [self selectRow:keep == NSNotFound ? 0 : (NSInteger)keep];
    _empty.hidden = _shown.count > 0;
    _empty.stringValue = q.length ? L(@"No matches") : L(@"Nothing copied yet. Copy something and it shows up here.");
}

- (nullable ClipItem *)selectedItem {
    NSInteger r = _table.selectedRow;
    return (r >= 0 && r < (NSInteger)_shown.count) ? _shown[r] : nil;
}

- (void)selectRow:(NSInteger)row {
    if (_shown.count == 0) { [_table deselectAll:nil]; return; }
    row = MAX(0, MIN(row, (NSInteger)_shown.count - 1));
    [_table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
    [_table scrollRowToVisible:row];
}

#pragma mark Table

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView { return _shown.count; }

- (NSTableRowView *)tableView:(NSTableView *)tableView rowViewForRow:(NSInteger)row {
    return [ClipTableRowView new];
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    ClipRowView *v = [tableView makeViewWithIdentifier:@"row" owner:self];
    if (!v) {
        v = [[ClipRowView alloc] initWithFrame:NSMakeRect(0, 0, kWidth, kRowHeight)];
        v.identifier = @"row";
    }
    ClipItem *item = _shown[row];
    v.titleLabel.stringValue = item.title.length ? item.title : @" ";
    v.icon.image = [self iconForItem:item];
    v.icon.contentTintColor = NSColor.secondaryLabelColor;

    NSMutableArray *detail = [NSMutableArray array];
    if (item.kind == ClipKindImage) [detail addObject:L(@"Image")];
    else if (item.kind == ClipKindFiles) {
        NSUInteger n = item.paths.count;
        [detail addObject:n == 1 ? L(@"File") : [NSString stringWithFormat:L(@"%lu files"), (unsigned long)n]];
    } else {
        NSString *trimmed = [item.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSUInteger lines = [trimmed componentsSeparatedByString:@"\n"].count;
        if (lines > 1) [detail addObject:[NSString stringWithFormat:L(@"%lu lines"), (unsigned long)lines]];
    }
    if (item.appName) [detail addObject:item.appName];
    [detail addObject:[_relative localizedStringForDate:item.date relativeToDate:[NSDate date]]];
    v.detailLabel.stringValue = [detail componentsJoinedByString:@" · "];

    v.pin.hidden = !item.pinned;
    v.badge.stringValue = row < 9 ? [NSString stringWithFormat:@"⌘%ld", (long)row + 1] : @"";
    v.toolTip = item.kind == ClipKindText ? (item.text.length > 1500 ? [[item.text substringToIndex:1500] stringByAppendingString:@"…"] : item.text) : item.text;
    return v;
}

- (NSImage *)iconForItem:(ClipItem *)item {
    if (item.kind == ClipKindImage) {
        NSImage *img = [[ClipStore shared] imageForItem:item];
        if (img) return img;
    }
    if (item.kind == ClipKindFiles && item.paths.count) {
        return [NSWorkspace.sharedWorkspace iconForFile:item.paths.firstObject];
    }
    if (item.appBundleID) {
        NSImage *cached = [_appIcons objectForKey:item.appBundleID];
        if (cached) return cached;
        NSURL *url = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:item.appBundleID];
        if (url) {
            NSImage *icon = [NSWorkspace.sharedWorkspace iconForFile:url.path];
            [_appIcons setObject:icon forKey:item.appBundleID];
            return icon;
        }
    }
    return [NSImage imageWithSystemSymbolName:@"doc.on.clipboard" accessibilityDescription:nil];
}

- (void)rowClicked:(id)sender {
    NSInteger row = _table.clickedRow;
    if (row < 0 || row >= (NSInteger)_shown.count) return;
    [self choose:_shown[row] paste:YES];
}

- (void)choose:(ClipItem *)item paste:(BOOL)paste {
    [self hidePanel];
    if (self.onChoose) self.onChoose(item, paste);
}

#pragma mark Keyboard

- (void)controlTextDidChange:(NSNotification *)note { [self reload]; }

- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)command {
    if (command == @selector(moveDown:)) { [self selectRow:_table.selectedRow + 1]; return YES; }
    if (command == @selector(moveUp:)) { [self selectRow:_table.selectedRow - 1]; return YES; }
    if (command == @selector(pageDown:) || command == @selector(scrollPageDown:)) { [self selectRow:_table.selectedRow + 8]; return YES; }
    if (command == @selector(pageUp:) || command == @selector(scrollPageUp:)) { [self selectRow:_table.selectedRow - 8]; return YES; }
    if (command == @selector(insertNewline:)) {
        ClipItem *item = [self selectedItem];
        if (item) [self choose:item paste:YES];
        return YES;
    }
    if (command == @selector(cancelOperation:)) {
        if (_search.stringValue.length) { _search.stringValue = @""; [self reload]; }
        else [self hidePanel];
        return YES;
    }
    return NO;
}

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    NSEventModifierFlags mods = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask;
    if (!(mods & NSEventModifierFlagCommand)) return [super performKeyEquivalent:event];
    NSString *chars = event.charactersIgnoringModifiers.lowercaseString;
    ClipItem *item = [self selectedItem];

    if (chars.length == 1) {
        unichar c = [chars characterAtIndex:0];
        if (c >= '1' && c <= '9') {
            NSInteger row = c - '1';
            if (row < (NSInteger)_shown.count) [self choose:_shown[row] paste:YES];
            return YES;
        }
        if (c == 'p' && item) { [[ClipStore shared] togglePin:item]; return YES; }
        if ((c == NSDeleteCharacter || c == NSBackspaceCharacter) && item) {
            NSInteger row = _table.selectedRow;
            [[ClipStore shared] removeItem:item];
            [self reload];
            [self selectRow:row];
            return YES;
        }
        if ((c == '\r' || c == 3) && item) { [self choose:item paste:NO]; return YES; }
        if (c == 'f') { [self makeFirstResponder:_search]; return YES; }
        if (c == 'w') { [self hidePanel]; return YES; }
    }
    return [super performKeyEquivalent:event];
}

#pragma mark Right-click menu

- (void)menuNeedsUpdate:(NSMenu *)menu {
    [menu removeAllItems];
    NSInteger row = _table.clickedRow;
    if (row < 0 || row >= (NSInteger)_shown.count) return;
    ClipItem *item = _shown[row];
    NSMenuItem *paste = [menu addItemWithTitle:L(@"Paste") action:@selector(menuPaste:) keyEquivalent:@""];
    NSMenuItem *copy = [menu addItemWithTitle:L(@"Copy") action:@selector(menuCopy:) keyEquivalent:@""];
    NSMenuItem *pin = [menu addItemWithTitle:item.pinned ? L(@"Unpin") : L(@"Pin") action:@selector(menuPin:) keyEquivalent:@""];
    [menu addItem:[NSMenuItem separatorItem]];
    NSMenuItem *del = [menu addItemWithTitle:L(@"Delete") action:@selector(menuDelete:) keyEquivalent:@""];
    for (NSMenuItem *m in @[paste, copy, pin, del]) { m.target = self; m.representedObject = item; }
}

- (void)menuPaste:(NSMenuItem *)m { [self choose:m.representedObject paste:YES]; }
- (void)menuCopy:(NSMenuItem *)m { [self choose:m.representedObject paste:NO]; }
- (void)menuPin:(NSMenuItem *)m { [[ClipStore shared] togglePin:m.representedObject]; }
- (void)menuDelete:(NSMenuItem *)m { [[ClipStore shared] removeItem:m.representedObject]; }

@end
