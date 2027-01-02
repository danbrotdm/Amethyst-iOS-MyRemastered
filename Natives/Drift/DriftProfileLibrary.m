#import "DriftProfileLibrary.h"
#import "DriftAppearance.h"
#import "../PLVersionIdentity.h"

@implementation DriftInstanceSummary
@end

static NSString *DriftProfileStringValue(id value){
    return [value isKindOfClass:NSString.class]?value:@"";
}
static NSTimeInterval DriftProfileTimestamp(id value){
    if([value isKindOfClass:NSNumber.class]||[value isKindOfClass:NSString.class]){
        double timestamp=[value doubleValue];return isfinite(timestamp)&&timestamp>0?timestamp:0;
    }
    return 0;
}
static NSString *DriftProfileLoader(NSString *version){
    NSString *lower=version.lowercaseString;
    for(NSString *loader in @[@"NeoForge",@"Fabric",@"Quilt",@"OptiFine",@"Forge"])
        if([lower containsString:loader.lowercaseString])return loader;
    // A custom version id may not disclose which loader was used.
    return @"";
}
static NSString *DriftProfileRuntime(id raw){
    if([raw isKindOfClass:NSDictionary.class])raw=raw[@"majorVersion"];
    if(![raw isKindOfClass:NSNumber.class]&&![raw isKindOfClass:NSString.class])return NSLocalizedString(@"Java automatic",nil);
    NSInteger major=[raw integerValue];
    return major>0?[NSString stringWithFormat:@"Java %ld",(long)major]:NSLocalizedString(@"Java automatic",nil);
}
static NSString *DriftProfilePlayed(NSTimeInterval timestamp){
    if(timestamp<=0)return NSLocalizedString(@"Not played yet",nil);
    NSDate *date=[NSDate dateWithTimeIntervalSince1970:timestamp];NSCalendar *calendar=NSCalendar.currentCalendar;
    if([calendar isDateInToday:date])return NSLocalizedString(@"Today",nil);
    if([calendar isDateInYesterday:date])return NSLocalizedString(@"Yesterday",nil);
    return [NSDateFormatter localizedStringFromDate:date dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterNoStyle];
}
@interface DriftProfileLibrary ()
@property(nonatomic,copy,readwrite) NSArray<DriftInstanceSummary *> *profiles,*recents;
@property(nonatomic,strong,readwrite,nullable) DriftInstanceSummary *selected;
@end

@implementation DriftProfileLibrary
- (instancetype)initWithProfiles:(NSDictionary *)profiles selectedIdentifier:(nullable NSString *)identifier{
    if((self=[super init])){
        NSMutableArray<DriftInstanceSummary *> *records=[NSMutableArray array];
        for(id key in profiles){
            if(![key isKindOfClass:NSString.class]||![key length]||![profiles[key] isKindOfClass:NSDictionary.class])continue;
            NSDictionary *raw=profiles[key];DriftInstanceSummary *summary=[DriftInstanceSummary new];
            summary.identifier=key;summary.name=DriftProfileStringValue(raw[@"name"]);if(!summary.name.length)summary.name=key;
            summary.version=DriftProfileStringValue(raw[@"lastVersionId"]);
            NSDictionary *identity=PLParseVersionIdentity(summary.version);
            summary.displayVersion=DriftProfileStringValue(identity[@"minecraft"]);
            summary.loader=DriftProfileLoader(summary.version);
            summary.javaRuntime=DriftProfileRuntime(raw[@"javaVersion"]);summary.lastPlayed=DriftProfileTimestamp(raw[@"lastPlayed"]);
            NSMutableArray *parts=[NSMutableArray arrayWithObject:summary.displayVersion.length?summary.displayVersion:NSLocalizedString(@"Version not selected",nil)];
            if(summary.loader.length)[parts addObject:summary.loader];[parts addObject:DriftProfilePlayed(summary.lastPlayed)];
            summary.subtitle=[parts componentsJoinedByString:@" · "];
            BOOL fabric=[summary.loader isEqual:@"Fabric"];
            NSString *art=DriftProfileStringValue(raw[@"driftArtwork"]);
            NSDictionary *artwork=@{@"grass":@[@"grassblock",@0x587f55],@"fabric":@[@"weave",@0x99704a],@"forge":@[@"anvil",@0x637b9a],@"blue":@[@"shard",@0x457b9f],@"amber":@[@"sun",@0xa57542],@"purple":@[@"packs",@0x8063aa]};
            NSArray *choice=artwork[art];if(!choice)choice=artwork[fabric?@"fabric":@"grass"];
            unsigned rgb=[choice[1] unsignedIntValue];summary.icon=DriftIcon(choice[0],![choice[0] isEqual:@"grassblock"]);
            if(!artwork[art]){
                NSString *kind=DriftProfileStringValue(identity[@"loader"]);
                UIImage *loader=DriftLoaderArtwork(kind);
                if(loader)summary.icon=loader;
                else if(!kind.length)summary.icon=DriftMinecraftArtwork(DriftVersionArtworkType(summary.version));
                else summary.icon=DriftIcon(@"cube",YES);
            }
            summary.tileColor=[UIColor colorWithRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
            [records addObject:summary];
        }
        self.profiles=[records sortedArrayUsingComparator:^NSComparisonResult(DriftInstanceSummary *a,DriftInstanceSummary *b){
            NSComparisonResult order=[a.name localizedCaseInsensitiveCompare:b.name];return order==NSOrderedSame?[a.identifier compare:b.identifier]:order;
        }];
        self.selected=identifier.length?[self profileWithIdentifier:identifier]:nil;
        NSArray *ordered=[self.profiles sortedArrayUsingComparator:^NSComparisonResult(DriftInstanceSummary *a,DriftInstanceSummary *b){
            if(a.lastPlayed>b.lastPlayed)return NSOrderedAscending;if(a.lastPlayed<b.lastPlayed)return NSOrderedDescending;return [a.identifier compare:b.identifier];
        }];
        NSMutableArray *recents=[NSMutableArray array];
        for(DriftInstanceSummary *r in ordered){
            if(r.lastPlayed<=0||[r.identifier isEqual:identifier])continue;
            [recents addObject:r];if(recents.count==3)break;
        }
        self.recents=recents;
    }return self;
}
- (DriftInstanceSummary *)profileWithIdentifier:(NSString *)identifier{
    for(DriftInstanceSummary *r in self.profiles)if([r.identifier isEqual:identifier])return r;
    return nil;
}
- (void)populateHomeState:(DriftHomeState *)state{
    if(self.selected)state.selected=self.selected;
    else {
        DriftProfileSummary *empty=[DriftProfileSummary new];
        empty.identifier=@"";empty.name=NSLocalizedString(@"Select an instance",nil);
        empty.subtitle=NSLocalizedString(@"Choose a profile to play",nil);
        state.selected=empty;
    }
    state.recents=self.recents;
    state.launchEnabled=state.launchEnabled&&self.selected.version.length>0;
    state.runtime=self.selected.javaRuntime?:NSLocalizedString(@"Java automatic",nil);
}
- (NSArray<DriftInstanceSummary *> *)matchingQuery:(NSString *)query{
    NSString *q=[query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!q.length)return self.profiles;
    NSMutableArray *matches=[NSMutableArray array];
    for(DriftInstanceSummary *r in self.profiles)
        if([r.name localizedCaseInsensitiveContainsString:q]||[r.version localizedCaseInsensitiveContainsString:q]||[r.displayVersion localizedCaseInsensitiveContainsString:q]||[r.loader localizedCaseInsensitiveContainsString:q])[matches addObject:r];
    return matches;
}
@end
