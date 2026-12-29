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

NS_ASSUME_NONNULL_END
