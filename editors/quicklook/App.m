#import "Preview.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface BPAppDelegate : NSObject <NSApplicationDelegate, NSWindowDelegate>
@property(nonatomic, strong) NSMutableArray<NSWindowController *> *windows;
@end

@implementation BPAppDelegate
- (void)showWindow:(NSViewController *)controller title:(NSString *)title {
    NSWindow *window = [NSWindow windowWithContentViewController:controller];
    window.delegate = self;
    window.title = title;
    [window setContentSize:NSMakeSize(900, 650)];
    NSWindowController *owner = [[NSWindowController alloc] initWithWindow:window];
    [self.windows addObject:owner];
    [window center];
    [owner showWindow:nil];
}

- (void)windowWillClose:(NSNotification *)notification {
    NSIndexSet *closed = [self.windows indexesOfObjectsPassingTest:
        ^BOOL(NSWindowController *owner, NSUInteger index, BOOL *stop) {
            return owner.window == notification.object;
        }];
    [self.windows removeObjectsAtIndexes:closed];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    if (!self.windows) self.windows = [NSMutableArray array];
    NSViewController *welcome = [[NSViewController alloc] init];
    welcome.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 900, 650)];
    NSTextField *label = [NSTextField wrappingLabelWithString:
        @"Blood Quick Look\n\nSelect a .blood file in Finder and press Space.\n\n"
         "If previews are not available, enable Blood Preview in System Settings > "
         "General > Login Items & Extensions > Quick Look."];
    label.frame = NSMakeRect(180, 300, 540, 170);
    label.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin;
    label.font = [NSFont systemFontOfSize:17];
    [welcome.view addSubview:label];
    NSButton *button = [NSButton buttonWithTitle:@"Choose Blood File..." target:self action:@selector(chooseFile:)];
    button.frame = NSMakeRect(345, 245, 210, 36);
    button.autoresizingMask = label.autoresizingMask;
    [welcome.view addSubview:button];
    [self showWindow:welcome title:@"Blood Quick Look"];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)previewURL:(NSURL *)url {
    BOOL access = [url startAccessingSecurityScopedResource];
    BPPreviewController *controller = [[BPPreviewController alloc] init];
    [self showWindow:controller title:url.lastPathComponent];
    [controller preparePreviewOfFileAtURL:url completionHandler:^(NSError *error) {
        if (access) [url stopAccessingSecurityScopedResource];
        if (error) {
            [[NSAlert alertWithError:error] beginSheetModalForWindow:controller.view.window completionHandler:nil];
        }
    }];
}

- (void)chooseFile:(id)sender {
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.allowedContentTypes = @[[UTType typeWithIdentifier:@"com.anomalyco.blood.source"]];
    panel.canChooseDirectories = NO;
    if ([panel runModal] == NSModalResponseOK) [self previewURL:panel.URL];
}

- (void)application:(NSApplication *)application openURLs:(NSArray<NSURL *> *)urls {
    if (!self.windows) self.windows = [NSMutableArray array];
    for (NSURL *url in urls) [self previewURL:url];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    return YES;
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        BPAppDelegate *delegate = [[BPAppDelegate alloc] init];
        app.delegate = delegate;
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        [app run];
    }
    return 0;
}
