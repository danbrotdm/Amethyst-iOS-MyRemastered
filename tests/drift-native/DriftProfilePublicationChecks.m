#import "../../Natives/PLProfiles.h"
static BOOL failNextWrite;
// Test-only file services: actual profile implementation executes against a
// disposable directory and injected write failure, never the user's stores.
id getPrefObject(NSString *key){return nil;}
NSMutableDictionary *parseJSONFromFile(NSString *path){
    NSData *data=[NSData dataWithContentsOfFile:path];id record=data?[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil]:nil;
    return [record isKindOfClass:NSMutableDictionary.class]?record:[NSMutableDictionary dictionary];
}
NSError *saveJSONToFile(NSDictionary *record,NSString *path){
    if(failNextWrite){failNextWrite=NO;return [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteNoPermissionError userInfo:nil];}
    NSError *error=nil;NSData *data=[NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingPrettyPrinted error:&error];if(!data)return error;if(![data writeToFile:path options:NSDataWritingAtomic error:&error])return error;return nil;
}
void customNSLog(const char *file,int line,const char *fn,NSString *format,...){}
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftProfilePublication" reason:reason userInfo:nil];}
void DriftCheckProfilePublication(void){
    NSString *folder=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    Require([NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil],@"Could not create disposable profile store");
    @try{
        PLProfiles *store=[PLProfiles new];store.profilePath=[folder stringByAppendingPathComponent:@"launcher_profiles.json"];store.profileDict=[@{@"profiles":[@{@"existing":[@{@"name":@"existing",@"lastVersionId":@"old"} mutableCopy]} mutableCopy],@"selectedProfile":@"existing"} mutableCopy];[store save];
        NSMutableDictionary *profile=[@{@"name":@"new",@"lastVersionId":@"fabric-loader-0.16.0-1.21.1",@"gameDir":@"./custom_gamedir/import"} mutableCopy];NSError *error=nil;
        failNextWrite=YES;Require(![store insertNewProfile:profile withName:@"new" error:&error]&&error!=nil,@"Profile write failure must prevent publication");
        Require(store.profiles.count==1&&store.profiles[@"existing"]&&!store.profiles[@"new"],@"Existing memory store must survive failed write");
        NSDictionary *disk=parseJSONFromFile(store.profilePath);Require([disk[@"profiles"] count]==1&&disk[@"profiles"][@"existing"]!=nil,@"Failed write must preserve original persisted profile");
        error=nil;Require([store insertNewProfile:profile withName:@"new" error:&error]&&!error,@"Retry should publish after atomic write");
        disk=parseJSONFromFile(store.profilePath);Require([disk[@"profiles"][@"new"][@"lastVersionId"] isEqual:profile[@"lastVersionId"]]&&[disk[@"profiles"][@"new"][@"gameDir"] isEqual:profile[@"gameDir"]]&&[disk[@"selectedProfile"] isEqual:@"existing"],@"Exact raw ID/game directory must reopen without changing selection");
        Require(![store insertNewProfile:profile withName:@"existing" error:nil],@"Existing profile must never be replaced by import");
        NSMutableDictionary *renamed=[profile mutableCopy];renamed[@"name"]=@"renamed";failNextWrite=YES;
        Require(![store replaceProfileNamed:@"new" expected:profile replacement:renamed newName:@"renamed" error:&error]&&store.profiles[@"new"]&&!store.profiles[@"renamed"],@"Failed edit must preserve old profile");
        Require([store replaceProfileNamed:@"new" expected:profile replacement:renamed newName:@"renamed" error:nil],@"Verified rename should write exact key");
        disk=parseJSONFromFile(store.profilePath);Require([disk[@"profiles"][@"renamed"][@"lastVersionId"] isEqual:profile[@"lastVersionId"]]&&!disk[@"profiles"][@"new"],@"Renamed profile must reopen under exact key");
        failNextWrite=YES;Require(![store removeProfileNamed:@"existing" expected:store.profiles[@"existing"] error:&error]&&store.profiles[@"existing"]&&[store.selectedProfileName isEqual:@"existing"],@"Failed removal must preserve selected profile and files");
        Require([store removeProfileNamed:@"existing" expected:store.profiles[@"existing"] error:nil]&&[store.selectedProfileName isEqual:@"renamed"],@"Remove selected profile must atomically switch to remaining profile");
        disk=parseJSONFromFile(store.profilePath);Require(!disk[@"profiles"][@"existing"]&&[disk[@"selectedProfile"] isEqual:@"renamed"],@"Profile removal must reopen with valid selection");
        Require(![store removeProfileNamed:@"renamed" expected:renamed error:nil],@"Last profile must remain");
    }@finally{[NSFileManager.defaultManager removeItemAtPath:folder error:nil];}
}
