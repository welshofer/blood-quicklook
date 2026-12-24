#import "Preview.h"
#import "Highlight.h"

static const NSUInteger BPMaximumBytes = 1024 * 1024;

static NSError *BPError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"com.anomalyco.blood.preview" code:code
                          userInfo:@{NSLocalizedDescriptionKey: message}];
}

NSAttributedString *BPReadPreview(NSURL *url, NSError **error) {
    NSNumber *regular = nil;
    if (![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:error]) return nil;
    if (!regular.boolValue) {
        *error = BPError(1, @"Only regular source files can be previewed.");
        return nil;
    }
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:url error:error];
    if (!handle) return nil;
    NSData *data = [handle readDataUpToLength:BPMaximumBytes + 1 error:error];
    NSError *closeError = nil;
    BOOL closed = [handle closeAndReturnError:&closeError];
    if (!data) return nil;
    if (!closed) {
        *error = closeError;
        return nil;
    }
    if (data.length > BPMaximumBytes) {
        *error = BPError(2, @"This file exceeds the 1 MiB preview limit. Open it in your editor.");
        return nil;
    }
    NSString *source = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!source) {
        *error = BPError(3, @"Blood previews require valid UTF-8 source text.");
        return nil;
    }
    // Re-encode so a UTF-8 BOM, consumed by NSString, cannot shift attribute ranges.
    NSData *utf8 = [source dataUsingEncoding:NSUTF8StringEncoding];
    NSMutableData *tones = [NSMutableData dataWithLength:utf8.length];
    if (blood_thread_enter() != 0) {
        *error = BPError(4, @"The Blood highlighting runtime could not start.");
        return nil;
    }
    BOOL highlighted = blood_preview_highlight(utf8.bytes, utf8.length,
                                               tones.mutableBytes, tones.length);
    if (!highlighted) {
        const char *trap = blood_last_trap_msg();
        NSString *detail = trap ? [NSString stringWithUTF8String:trap] : nil;
        *error = BPError(5, detail ?: @"The Blood lexer could not highlight this source.");
    }
    blood_thread_leave();
    if (!highlighted) return nil;

    NSArray<NSColor *> *palette = @[
        NSColor.labelColor, NSColor.systemPurpleColor, NSColor.systemGreenColor,
        NSColor.secondaryLabelColor, NSColor.systemOrangeColor,
        NSColor.systemTealColor, NSColor.systemBlueColor
    ];
    NSMutableAttributedString *result = [[NSMutableAttributedString alloc] initWithString:source
        attributes:@{NSFontAttributeName: [NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightRegular],
                     NSForegroundColorAttributeName: NSColor.labelColor}];
    const uint8_t *bytes = utf8.bytes;
    const uint8_t *ids = tones.bytes;
    NSUInteger offset = 0;
    NSUInteger utf16 = 0;
    while (offset < utf8.length) {
        NSUInteger end = offset + 1;
        while (end < utf8.length && ids[end] == ids[offset]) end++;
        NSString *run = [[NSString alloc] initWithBytes:bytes + offset length:end - offset
                                             encoding:NSUTF8StringEncoding];
        if (!run || ids[offset] >= palette.count) {
            *error = BPError(6, @"The Blood lexer returned invalid source spans.");
            return nil;
        }
        [result addAttribute:NSForegroundColorAttributeName value:palette[ids[offset]]
                       range:NSMakeRange(utf16, run.length)];
        utf16 += run.length;
        offset = end;
    }
    return result;
}

@interface BPPreviewController ()
@property(nonatomic, strong) NSTextView *sourceView;
@property(nonatomic) NSUInteger generation;
@end

@implementation BPPreviewController

- (void)loadView {
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, 900, 650)];
    scroll.hasVerticalScroller = YES;
    scroll.hasHorizontalScroller = YES;
    scroll.autohidesScrollers = YES;
    NSTextView *text = [[NSTextView alloc] initWithFrame:scroll.bounds];
    text.editable = NO;
    text.selectable = YES;
    text.richText = NO;
    text.automaticLinkDetectionEnabled = NO;
    text.automaticDataDetectionEnabled = NO;
    text.horizontallyResizable = YES;
    text.verticallyResizable = YES;
    text.minSize = NSMakeSize(0, 0);
    text.maxSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    text.textContainer.containerSize = NSMakeSize(CGFLOAT_MAX, CGFLOAT_MAX);
    text.textContainer.widthTracksTextView = NO;
    text.textContainerInset = NSMakeSize(20, 16);
    text.autoresizingMask = NSViewWidthSizable;
    text.backgroundColor = NSColor.textBackgroundColor;
    scroll.documentView = text;
    self.sourceView = text;
    self.view = scroll;
    self.preferredContentSize = NSMakeSize(900, 650);
}

- (void)preparePreviewOfFileAtURL:(NSURL *)url
              completionHandler:(void (^)(NSError * _Nullable))handler {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSUInteger generation = ++self.generation;
        [self.view setNeedsDisplay:YES];
        [self.sourceView.textStorage setAttributedString:[[NSAttributedString alloc] initWithString:@""]];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            @autoreleasepool {
                NSError *error = nil;
                NSAttributedString *preview = BPReadPreview(url, &error);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (generation != self.generation) {
                        handler([NSError errorWithDomain:NSCocoaErrorDomain code:NSUserCancelledError userInfo:nil]);
                        return;
                    }
                    if (preview) {
                        [self.sourceView.textStorage setAttributedString:preview];
                        [self.sourceView scrollRangeToVisible:NSMakeRange(0, 0)];
                    }
                    handler(error);
                });
            }
        });
    });
}
@end
