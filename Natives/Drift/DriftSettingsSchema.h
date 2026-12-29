#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
/// Stable settings route and preference identities extracted from the approved
/// inventory and the implementation's actual preference keys.
NSArray<NSDictionary *> *DriftSettingsDirectory(void);
NSArray<NSDictionary *> *DriftSettingsFields(void);
NSArray<NSDictionary *> *DriftSettingsChildRoutes(NSString *route);
NSDictionary * _Nullable DriftSettingsRoute(NSString *route);
NS_ASSUME_NONNULL_END
