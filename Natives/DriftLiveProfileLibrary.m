#import "DriftLiveProfileLibrary.h"
#import "PLProfiles.h"
#import "LauncherPreferences.h"
#import "PLCatalogState.h"

@implementation DriftLiveProfileLibrary
- (DriftProfileLibrary *)snapshot{
    PLProfiles *store=PLProfiles.current;
    DriftProfileLibrary *library=[[DriftProfileLibrary alloc]initWithProfiles:store.profiles selectedIdentifier:store.selectedProfileName];
    id release=getPrefObject(@"internal.latest_version.release"),snapshot=getPrefObject(@"internal.latest_version.snapshot");
    for(DriftInstanceSummary *p in library.profiles){
        if(![p.version isEqual:@"latest-release"]&&![p.version isEqual:@"latest-snapshot"])continue;
        const char *resolved=PLCatalogResolveAlias(p.version.UTF8String,[release isKindOfClass:NSString.class]?[release UTF8String]:NULL,[snapshot isKindOfClass:NSString.class]?[snapshot UTF8String]:NULL);
        if(resolved){NSString *old=p.displayVersion;p.displayVersion=[NSString stringWithUTF8String:resolved];if([p.subtitle hasPrefix:old])p.subtitle=[p.subtitle stringByReplacingCharactersInRange:NSMakeRange(0,old.length) withString:p.displayVersion];}
    }
    return library;
}
- (BOOL)selectIdentifier:(NSString *)identifier{
    PLProfiles *store=PLProfiles.current;
    // Re-read the authoritative store instead of trusting an old UI snapshot.
    if(!identifier.length||![store.profiles[identifier] isKindOfClass:NSDictionary.class])return NO;
    if(![store.selectedProfileName isEqual:identifier])store.selectedProfileName=identifier;
    return [store.selectedProfileName isEqual:identifier];
}
@end
