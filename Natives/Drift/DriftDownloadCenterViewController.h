#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, DriftTransferAction) {
    DriftTransferPause, DriftTransferResume, DriftTransferRetry, DriftTransferCancel, DriftTransferRemove
};

/// Snapshot of real task data; the view never creates or mutates downloads.
@interface DriftDownloadRecord : NSObject
@property(nonatomic,copy) NSString *identifier,*name,*status,*detail,*source;
@property(nonatomic,copy) NSArray<NSString *> *stages;
@property(nonatomic,copy,nullable) NSString *errorMessage;
@property(nonatomic) double progress;
@property(nonatomic) BOOL active,canPause,canResume,canRetry,canCancel,canRemove,successful;
@end

@interface DriftDownloadCenterViewController : UIViewController
@property(nonatomic,copy,nullable) void (^didAct)(DriftTransferAction action, NSString *identifier);
@property(nonatomic,copy,nullable) void (^didRequestBack)(void);
- (instancetype)initWithDark:(BOOL)dark;
// The shell supplies its actual content width after safe-area/rail layout.
- (void)setDriftContentWidth:(CGFloat)width;
- (BOOL)showTransferIdentifier:(NSString *)identifier;
- (void)applyTransfers:(NSArray<DriftDownloadRecord *> *)transfers history:(NSArray<DriftDownloadRecord *> *)history;
@end

NS_ASSUME_NONNULL_END
