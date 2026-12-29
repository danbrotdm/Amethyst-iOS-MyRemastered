#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
typedef void (^DriftAIReply)(NSString * _Nullable error);
/// Presentation-only dictionaries: session id/title/date, provider id/name/model/configured, and role/content messages.
@interface DriftAIViewController : UIViewController
@property(nonatomic,copy,nullable) NSString * (^createSession)(void);
@property(nonatomic,copy,nullable) void (^openSession)(NSString *);
@property(nonatomic,copy,nullable) void (^deleteSession)(NSString *);
@property(nonatomic,copy,nullable) void (^renameSession)(NSString *,NSString *);
@property(nonatomic,copy,nullable) void (^pinSession)(NSString *,BOOL);
@property(nonatomic,copy,nullable) void (^selectProvider)(NSString *);
@property(nonatomic,copy,nullable) void (^sendMessage)(NSString *,NSString *,DriftAIReply);
@property(nonatomic,copy,nullable) void (^stopMessage)(void);
@property(nonatomic,copy,nullable) NSDictionary * _Nullable (^providerDetails)(NSString *);
@property(nonatomic,copy,nullable) void (^saveProvider)(NSString * _Nullable,NSDictionary *,DriftAIReply);
@property(nonatomic,copy,nullable) void (^testProvider)(NSString * _Nullable,NSDictionary *,DriftAIReply);
@property(nonatomic,copy,nullable) void (^deleteProvider)(NSString *);
@property(nonatomic,copy,nullable) void (^openSafety)(void);
@property(nonatomic,copy,nullable) NSAttributedString * (^formatMessage)(NSString *);
- (instancetype)initWithDark:(BOOL)dark liquid:(BOOL)liquid;
- (void)applySessions:(NSArray<NSDictionary *> *)sessions providers:(NSArray<NSDictionary *> *)providers selectedProvider:(nullable NSString *)provider;
- (void)applyMessages:(NSArray<NSDictionary *> *)messages session:(NSString *)identifier busy:(BOOL)busy;
- (void)setDriftContentWidth:(CGFloat)width;
- (void)showProviders;
@end
NS_ASSUME_NONNULL_END
