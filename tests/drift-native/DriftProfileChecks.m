#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftProfileLibrary.h"
#import "../../Natives/Drift/DriftAppearance.h"

static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftProfileCheck" reason:reason userInfo:nil];}

void DriftCheckProfileLibrary(void){
    NSDictionary *source=@{
        @"stable-a":@{@"name":@"Shared label",@"lastVersionId":@"26.4",@"lastPlayed":@100},
        @"stable-b":@{@"name":@"Shared label",@"lastVersionId":@"fabric-loader-0.16.0-1.21.1",@"lastPlayed":@400,@"javaVersion":@{@"majorVersion":@21}},
        @"stable-c":@{@"name":@"Other",@"lastVersionId":@"1.20.4",@"lastPlayed":@200},
        @"broken":@"not a profile",
        @"missing-version":@{@"name":@"Incomplete profile"}
    };
    DriftProfileLibrary *library=[[DriftProfileLibrary alloc]initWithProfiles:source selectedIdentifier:@"stable-a"];
    Require(library.profiles.count==4,@"Valid stored but incomplete profiles must remain visible; malformed rows must not");
    Require([library.selected.identifier isEqual:@"stable-a"],@"Selection must use persistent dictionary key, not display name");
    Require(library.recents.count==2&&[library.recents[0].identifier isEqual:@"stable-b"]&&[library.recents[1].identifier isEqual:@"stable-c"],@"Recent profiles must be timestamp-ordered, exclude current and never-played");
    Require([library matchingQuery:@"fabric"].count==1&&[[library matchingQuery:@"fabric"].firstObject.identifier isEqual:@"stable-b"],@"Search must include actual version/loader");
    Require([library matchingQuery:@"shared label"].count==2,@"Same display names cannot collapse distinct profile IDs");
    Require([library profileWithIdentifier:@"missing-version"].version.length==0,@"Missing version must not be presented as installed or launchable");
    Require([[[library profileWithIdentifier:@"stable-b"] javaRuntime] isEqual:@"Java 21"],@"Mojang javaVersion dictionary must be read accurately");
    Require([[library profileWithIdentifier:@"stable-b"].subtitle containsString:@"Fabric"],@"Actual loader id should be rendered");
    Require([[library profileWithIdentifier:@"stable-b"].displayVersion isEqual:@"1.21.1"]&&[[library profileWithIdentifier:@"stable-b"].version isEqual:@"fabric-loader-0.16.0-1.21.1"],@"Display Minecraft version separately without losing exact launch identity");
    Require([library profileWithIdentifier:@"does-not-exist"]==nil,@"Unknown profile identifier must not resolve");
    DriftProfileLibrary *art=[[DriftProfileLibrary alloc]initWithProfiles:@{@"art":@{@"name":@"Art test",@"lastVersionId":@"26.4",@"driftArtwork":@"blue"},@"bad":@{@"name":@"Safe fallback",@"lastVersionId":@"26.4",@"driftArtwork":@"../../other"}} selectedIdentifier:@"art"];
    Require(art.selected.icon!=nil&&[art.selected.version isEqual:@"26.4"]&&![[art profileWithIdentifier:@"bad"].tileColor isEqual:art.selected.tileColor],@"Artwork choice must be bounded and must not alter launch identity");
    Require(DriftActionGlyph(@"back",17).renderingMode==UIImageRenderingModeAlwaysTemplate,@"Native actions must respect app tint");
    for(NSString *loader in @[@"fabric",@"forge",@"quilt",@"neoforge",@"optifine"]){
        UIImage *icon=DriftLoaderArtwork(loader);
        Require(icon!=nil&&icon.renderingMode==UIImageRenderingModeAlwaysOriginal,@"Loader art must be present and full color");
    }
    Require(DriftLoaderArtwork(@"../../forge")==nil,@"Untrusted loader path must not be read");
    Require(DriftMinecraftArtworkURL(@"unknown")==nil&&[DriftVersionArtworkType(@"latest-snapshot") isEqual:@"snapshot"],@"Unknown versions must not be presented as verified Mojang releases");
    Require(DriftMinecraftArtwork(@"release").renderingMode==UIImageRenderingModeAlwaysOriginal&&DriftMinecraftArtwork(@"snapshot").renderingMode==UIImageRenderingModeAlwaysOriginal,@"Official game identities must retain color");
    Require([library profileWithIdentifier:@"stable-b"].icon.renderingMode==UIImageRenderingModeAlwaysOriginal,@"Fabric instance must use original brand art");
    Require(art.selected.icon.renderingMode==UIImageRenderingModeAlwaysTemplate,@"Explicit custom artwork must take precedence");
    DriftProfileLibrary *empty=[[DriftProfileLibrary alloc]initWithProfiles:@{} selectedIdentifier:@"stale"];
    Require(!empty.selected&&empty.profiles.count==0&&empty.recents.count==0,@"No sample instance may be inserted into empty model");
    DriftHomeState *home=[DriftHomeState new];home.launchEnabled=YES;home.jitTitle=@"Fixture JIT";
    [library populateHomeState:home];Require([home.selected.identifier isEqual:@"stable-a"]&&home.launchEnabled&&home.recents.count==2&&[home.jitTitle isEqual:@"Fixture JIT"],@"Home must bind exact profiles without altering coordinator JIT state");
    [empty populateHomeState:home];Require(!home.launchEnabled&&!home.selected.identifier.length&&!home.recents.count,@"No current profile must disable Play without creating one");
}
