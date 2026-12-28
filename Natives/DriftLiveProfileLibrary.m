#import "DriftLiveProfileLibrary.h"
#import "PLProfiles.h"

@implementation DriftLiveProfileLibrary
- (DriftProfileLibrary *)snapshot{
    PLProfiles *store=PLProfiles.current;
    return [[DriftProfileLibrary alloc]initWithProfiles:store.profiles selectedIdentifier:store.selectedProfileName];
}
- (BOOL)selectIdentifier:(NSString *)identifier{
    PLProfiles *store=PLProfiles.current;
    // Re-read the authoritative store instead of trusting an old UI snapshot.
    if(!identifier.length||![store.profiles[identifier] isKindOfClass:NSDictionary.class])return NO;
    if(![store.selectedProfileName isEqual:identifier])store.selectedProfileName=identifier;
    return [store.selectedProfileName isEqual:identifier];
}
@end
