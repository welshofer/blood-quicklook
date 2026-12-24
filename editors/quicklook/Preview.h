#import <Cocoa/Cocoa.h>
#import <QuickLookUI/QuickLookUI.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSAttributedString * _Nullable BPReadPreview(NSURL *url, NSError **error);

@interface BPPreviewController : NSViewController <QLPreviewingController>
@end

NS_ASSUME_NONNULL_END
