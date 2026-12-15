// Draws the 1024x1024 Clipline icon: a clipboard with earlier copies stacked behind it.
// Build and run: clang -fobjc-arc -framework Cocoa scripts/render_icon.m -o /tmp/render_icon && /tmp/render_icon icon.png
// Then: scripts/make_icns.sh icon.png
#import <Cocoa/Cocoa.h>

static NSColor *C(CGFloat r, CGFloat g, CGFloat b, CGFloat a) { return [NSColor colorWithSRGBRed:r/255.0 green:g/255.0 blue:b/255.0 alpha:a]; }

static void Card(NSRect r, CGFloat radius, NSColor *fill, CGFloat angle) {
    NSAffineTransform *t = [NSAffineTransform transform];
    [t translateXBy:NSMidX(r) yBy:NSMidY(r)];
    [t rotateByDegrees:angle];
    [t translateXBy:-NSMidX(r) yBy:-NSMidY(r)];
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius];
    [p transformUsingAffineTransform:t];
    NSShadow *sh = [NSShadow new];
    sh.shadowColor = [NSColor colorWithWhite:0 alpha:0.25]; sh.shadowBlurRadius = 18; sh.shadowOffset = NSMakeSize(0, -8);
    [NSGraphicsContext saveGraphicsState]; [sh set]; [fill setFill]; [p fill]; [NSGraphicsContext restoreGraphicsState];
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        const CGFloat S = 1024;
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:S pixelsHigh:S
            bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        [NSGraphicsContext saveGraphicsState];
        [NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithBitmapImageRep:rep]];

        // Rounded-square background
        NSBezierPath *body = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(100, 100, 824, 824) xRadius:185 yRadius:185];
        NSShadow *sh = [NSShadow new];
        sh.shadowColor = [NSColor colorWithWhite:0 alpha:0.35]; sh.shadowBlurRadius = 28; sh.shadowOffset = NSMakeSize(0, -12);
        [NSGraphicsContext saveGraphicsState]; [sh set]; [C(13,148,136,1) setFill]; [body fill]; [NSGraphicsContext restoreGraphicsState];
        [[[NSGradient alloc] initWithStartingColor:C(16,185,129,1) endingColor:C(14,116,144,1)] drawInBezierPath:body angle:-60];
        [C(255,255,255,0.12) setStroke]; body.lineWidth = 3; [body stroke];
        [NSGraphicsContext saveGraphicsState];
        [body addClip];

        // Earlier copies, fanned out behind
        Card(NSMakeRect(330, 230, 420, 520), 40, C(255,255,255,0.35), 9);
        Card(NSMakeRect(300, 220, 420, 520), 40, C(255,255,255,0.55), 4);

        // The clipboard
        NSRect board = NSMakeRect(262, 196, 460, 580);
        Card(board, 48, C(236,253,245,1), 0);
        // Lines of text, the top one highlighted like a selected item
        [C(16,185,129,0.9) setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(312, 560, 360, 64) xRadius:16 yRadius:16] fill];
        [C(255,255,255,1) setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(336, 584, 230, 16) xRadius:8 yRadius:8] fill];
        CGFloat widths[] = {300, 250, 280, 200};
        for (int i = 0; i < 4; i++) {
            [C(15,118,110,0.45) setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(336, 486 - i * 74, widths[i], 18) xRadius:9 yRadius:9] fill];
        }

        // The clip
        Card(NSMakeRect(392, 728, 200, 92), 26, C(30,41,59,1), 0);
        [C(236,253,245,1) setFill];
        [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(462, 776, 60, 22) xRadius:11 yRadius:11] fill];

        [NSGraphicsContext restoreGraphicsState];
        [NSGraphicsContext restoreGraphicsState];
        NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        [png writeToFile:[NSString stringWithUTF8String:argc > 1 ? argv[1] : "icon.png"] atomically:YES];
    }
    return 0;
}
