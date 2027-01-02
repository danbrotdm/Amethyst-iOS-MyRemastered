#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger,DriftColorRole) {
    DriftBackground, DriftSurface, DriftRaisedSurface, DriftText, DriftMuted,
    DriftAccent, DriftBorder, DriftSuccess, DriftDanger, DriftPrimaryInk
};

void DriftConfigurePalette(NSString * _Nullable accent, NSString * _Nullable text, NSString * _Nullable surface, BOOL glassRim);
UIColor *DriftColor(DriftColorRole role, BOOL dark, BOOL home);
UIImage * _Nullable DriftIcon(NSString *name, BOOL templateImage);
UIVisualEffect *DriftMaterial(BOOL liquid, BOOL dark, BOOL interactive);
UIVisualEffectView *DriftGlass(BOOL liquid, BOOL dark, BOOL interactive, CGFloat radius);

// Source-backed launcher controls; never alter game/crop scroll views.
@interface DriftHintScrollView : UIScrollView
@end
@interface DriftHintTableView : UITableView
@end
UIView *DriftIconWell(NSString *name, BOOL dark, UIColor * _Nullable tone);
UIImage * _Nullable DriftGlyph(NSString *name, CGFloat points);
// Identity art stays full color; action symbols are independent of card and navigation art.
UIImage * _Nullable DriftActionGlyph(NSString *name, CGFloat points);
void DriftApplyActionGlyph(UIButton *button, NSString *name, CGFloat points, BOOL iconOnly);
UIImage * _Nullable DriftLoaderArtwork(NSString *kind);
NSString * _Nullable DriftMinecraftArtworkURL(NSString *type);
void DriftSetMinecraftArtwork(NSString *type, UIImage *image);
UIImage * _Nullable DriftMinecraftArtwork(NSString *type);
void DriftSetVersionArtworkManifest(NSArray *versions);
NSString *DriftVersionArtworkType(NSString *version);
// Reflow an explicitly selected group of trailing rows in reading order.
void DriftPairTrailingRows(UIStackView *stack, NSUInteger start);
void DriftStylePrimary(UIButton *button, BOOL dark, BOOL home);
void DriftSelectionFeedback(void);
void DriftSetGlassContrast(UIVisualEffectView *view, BOOL liquid, BOOL dark, BOOL interactive, CGFloat strength);
NS_ASSUME_NONNULL_END
