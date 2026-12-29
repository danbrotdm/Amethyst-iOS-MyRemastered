#import <UIKit/UIKit.h>
#import "DriftHomeView.h"

NS_ASSUME_NONNULL_BEGIN
/// Real store identity is the profile dictionary key, not the display name.
@interface DriftInstanceSummary : DriftProfileSummary
@property(nonatomic,copy) NSString *version,*displayVersion,*loader,*javaRuntime;
@property(nonatomic) NSTimeInterval lastPlayed;
@end

/// A read-only lifetime snapshot; no disk mutation and no inferred selection.
@interface DriftProfileLibrary : NSObject
@property(nonatomic,copy,readonly) NSArray<DriftInstanceSummary *> *profiles,*recents;
@property(nonatomic,strong,readonly,nullable) DriftInstanceSummary *selected;
- (instancetype)initWithProfiles:(NSDictionary *)profiles selectedIdentifier:(nullable NSString *)identifier;
- (nullable DriftInstanceSummary *)profileWithIdentifier:(NSString *)identifier;
- (NSArray<DriftInstanceSummary *> *)matchingQuery:(NSString *)query;
/// Fill profile-related fields only; the launch coordinator owns JIT/auth state.
- (void)populateHomeState:(DriftHomeState *)state;
@end
NS_ASSUME_NONNULL_END
