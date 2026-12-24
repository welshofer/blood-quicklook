#import "Preview.h"

static void Require(BOOL condition, NSString *message) {
    if (!condition) {
        fprintf(stderr, "%s\n", message.UTF8String);
        exit(1);
    }
}

static NSAttributedString *Read(NSURL *url, NSData *bytes) {
    NSError *error = nil;
    Require([bytes writeToURL:url options:NSDataWritingAtomic error:&error], error.description);
    NSAttributedString *preview = BPReadPreview(url, &error);
    Require(preview != nil && error == nil, error.description ?: @"Missing preview");
    return preview;
}

int main(void) {
    @autoreleasepool {
        NSFileManager *manager = NSFileManager.defaultManager;
        NSURL *directory = [NSURL fileURLWithPath:[NSTemporaryDirectory()
            stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
        NSError *error = nil;
        Require([manager createDirectoryAtURL:directory withIntermediateDirectories:NO
                                   attributes:nil error:&error], error.description);
        NSURL *file = [directory URLByAppendingPathComponent:@"sample.blood"];
        NSString *source = @"pub fn main() {\r\n    let text = \"\U0001f331\"\r\n    // note\r\n}\r\n";
        NSAttributedString *preview = Read(file, [source dataUsingEncoding:NSUTF8StringEncoding]);
        Require([preview.string isEqualToString:source], @"Preview changed source text");
        Require([[preview attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:nil]
            isEqual:NSColor.systemPurpleColor], @"Keyword was not highlighted");
        NSRange emoji = [source rangeOfString:@"\U0001f331"];
        Require([[preview attribute:NSForegroundColorAttributeName atIndex:emoji.location effectiveRange:nil]
            isEqual:NSColor.systemGreenColor], @"UTF-8 to UTF-16 ranges shifted");
        NSRange comment = [source rangeOfString:@"// note"];
        Require([[preview attribute:NSForegroundColorAttributeName atIndex:comment.location effectiveRange:nil]
            isEqual:NSColor.secondaryLabelColor], @"Comment range shifted after emoji");
        Require(Read(file, [NSData data]).length == 0, @"Empty file failed");
        const uint8_t bom[] = {0xef, 0xbb, 0xbf};
        NSMutableData *withBOM = [NSMutableData dataWithBytes:bom length:sizeof(bom)];
        [withBOM appendData:[source dataUsingEncoding:NSUTF8StringEncoding]];
        Require([Read(file, withBOM).string isEqualToString:source], @"BOM shifted the source");
        NSMutableData *atLimit = [NSMutableData dataWithLength:1024 * 1024];
        memset(atLimit.mutableBytes, ' ', atLimit.length);
        Require(Read(file, atLimit).length == atLimit.length, @"Exactly 1 MiB must be accepted");

        const uint8_t invalid[] = {0xff};
        Require([[NSData dataWithBytes:invalid length:1] writeToURL:file atomically:YES], @"Fixture write failed");
        Require(BPReadPreview(file, &error) == nil && error.code == 3, @"Invalid UTF-8 was accepted");
        error = nil;
        Require([[NSMutableData dataWithLength:1024 * 1024 + 1] writeToURL:file atomically:YES], @"Fixture write failed");
        Require(BPReadPreview(file, &error) == nil && error.code == 2, @"Oversized source was accepted");
        error = nil;
        Require(BPReadPreview(directory, &error) == nil && error.code == 1, @"Directory was accepted");
        error = nil;
        Require(BPReadPreview([directory URLByAppendingPathComponent:@"missing.blood"], &error) == nil
            && error != nil, @"Missing file did not report an error");

        Read(file, [source dataUsingEncoding:NSUTF8StringEncoding]);
        BPPreviewController *controller = [[BPPreviewController alloc] init];
        __block BOOL done = NO;
        [controller preparePreviewOfFileAtURL:file completionHandler:^(NSError *failure) {
            Require(failure == nil, failure.description);
            NSScrollView *scroll = (NSScrollView *)controller.view;
            NSTextView *text = (NSTextView *)scroll.documentView;
            Require([text.string isEqualToString:source], @"Controller did not show the source");
            Require(!text.editable && text.selectable, @"Preview must be read-only and selectable");
            done = YES;
        }];
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
        while (!done && deadline.timeIntervalSinceNow > 0) {
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
        }
        Require(done, @"Preview controller timed out");

        __block NSUInteger completions = 0;
        [controller preparePreviewOfFileAtURL:file completionHandler:^(NSError *failure) {
            Require([failure.domain isEqualToString:NSCocoaErrorDomain] && failure.code == NSUserCancelledError,
                    @"Superseded preview did not cancel");
            completions++;
        }];
        [controller preparePreviewOfFileAtURL:[directory URLByAppendingPathComponent:@"missing.blood"]
                           completionHandler:^(NSError *failure) {
            Require(failure != nil, @"Controller hid a read error");
            completions++;
        }];
        deadline = [NSDate dateWithTimeIntervalSinceNow:10];
        while (completions < 2 && deadline.timeIntervalSinceNow > 0) {
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
        }
        Require(completions == 2, @"Overlapping preview callbacks timed out");
        NSScrollView *scroll = (NSScrollView *)controller.view;
        Require(((NSTextView *)scroll.documentView).string.length == 0, @"Stale preview replaced a newer request");
        Require([manager removeItemAtURL:directory error:&error], error.description);
        puts("Quick Look native tests passed");
    }
    return 0;
}
