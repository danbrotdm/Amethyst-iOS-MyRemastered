#import "DriftLiveAccounts.h"
#import "authenticator/BaseAuthenticator.h"
#import "authenticator/ThirdPartyAuthenticator.h"
#import "LauncherPreferences.h"
#import "AvatarManager.h"
#import <AuthenticationServices/AuthenticationServices.h>

static NSString *DriftAccountDirectory(void){
    const char *home=getenv("POJAV_HOME");return home?[[@(home) stringByStandardizingPath] stringByAppendingPathComponent:@"accounts"]:nil;
}
static BOOL DriftValidAccountID(NSString *identifier){
    return [identifier isKindOfClass:NSString.class]&&identifier.length&&[identifier isEqual:identifier.lastPathComponent]&&![identifier isEqual:@"."]&&![identifier isEqual:@".."];
}
static NSDictionary *DriftAccountRecord(NSString *directory,NSString *identifier){
    if(!directory.length||!DriftValidAccountID(identifier))return nil;
    NSString *path=[directory stringByAppendingPathComponent:[identifier stringByAppendingPathExtension:@"json"]];
    NSDictionary *attr=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    if(![attr[NSFileType] isEqual:NSFileTypeRegular])return nil;
    NSData *data=[NSData dataWithContentsOfFile:path];id record=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;return [record isKindOfClass:NSDictionary.class]?record:nil;
}
static NSString *DriftAuthMessage(id status){
    if([status isKindOfClass:NSError.class])return [status localizedDescription];
    return [status isKindOfClass:NSString.class]&&[status length]?status:NSLocalizedString(@"Authentication did not complete.",nil);
}
@interface DriftLiveAccounts ()<ASWebAuthenticationPresentationContextProviding>
@property(nonatomic,readwrite,getter=isBusy) BOOL busy;
@property(nonatomic,weak) DriftAccountsViewController *controller;
@property(nonatomic,strong) BaseAuthenticator *previous,*pending;
@property(nonatomic,copy) NSString *previousID,*accountDirectory;
@property(nonatomic,copy) DriftAccountResult result;
@property(nonatomic,strong) ASWebAuthenticationSession *session;
@end
@implementation DriftLiveAccounts
- (DriftAccountsViewController *)makeAccountsWithDark:(BOOL)dark{
    DriftAccountsViewController *vc=[[DriftAccountsViewController alloc]initWithDark:dark];self.controller=vc;__weak typeof(self) weak=self;
    vc.selectAccount=^(NSString *identifier,DriftAccountResult result){[weak select:identifier result:result];};
    vc.signIn=^(NSString *kind,NSDictionary *input,DriftAccountResult result){[weak signIn:kind input:input result:result];};
    vc.signOut=^(NSString *identifier,DriftAccountResult result){[weak removeAccount:identifier result:result];};
    vc.didReturn=^{if(weak.didReturn)weak.didReturn();};
    vc.avatarAction=^(NSString *identifier,NSString *action){if(weak.avatarAction)weak.avatarAction(identifier,action);};
    [self refreshAccounts];return vc;
}
- (void)refreshAccounts{
    NSString *directory=DriftAccountDirectory();NSString *selected=getPrefObject(@"internal.selected_account");
    NSMutableArray *items=[NSMutableArray array];for(NSString *file in directory?[NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:nil]:@[]){
        if(![file.pathExtension isEqual:@"json"])continue;NSString *identifier=file.stringByDeletingPathExtension;NSDictionary *record=DriftAccountRecord(directory,identifier);
        DriftAccountSummary *item=[DriftAccountSummary summaryWithIdentifier:identifier record:record];if(!item)continue;
        item.avatar=[[AvatarManager sharedManager] avatarForAccount:identifier];[items addObject:item];
    }
    [items sortUsingComparator:^NSComparisonResult(DriftAccountSummary *a,DriftAccountSummary *b){NSComparisonResult order=[a.name localizedCaseInsensitiveCompare:b.name];return order==NSOrderedSame?[a.identifier compare:b.identifier]:order;}];
    [self.controller applyAccounts:items selected:selected];
}
- (BOOL)begin:(DriftAccountResult)result{
    if(self.busy){result(YES,NSLocalizedString(@"Another sign-in is still running.",nil));return NO;}
    NSString *directory=DriftAccountDirectory();if(!directory){result(YES,NSLocalizedString(@"Account storage is unavailable.",nil));return NO;}
    self.busy=YES;self.result=result;self.accountDirectory=directory;self.previous=[BaseAuthenticator current];self.previousID=getPrefObject(@"internal.selected_account")?:@"";if(self.didChange)self.didChange();return YES;
}
- (void)finish:(BOOL)success message:(NSString *)message{
    if(!self.busy)return;
    if(success){
        NSString *identifier=self.pending.authData[@"accountId"];
        if(![self.accountDirectory isEqual:DriftAccountDirectory()]||!DriftAccountRecord(self.accountDirectory,identifier)){success=NO;message=NSLocalizedString(@"The verified account was not saved to the active store.",nil);}
        else{[BaseAuthenticator setCurrent:self.pending];setPrefObject(@"internal.selected_account",identifier);}
    }
    if(!success&&[self.accountDirectory isEqual:DriftAccountDirectory()]){
        [BaseAuthenticator setCurrent:self.previous];setPrefObject(@"internal.selected_account",self.previousID?:@"");
    }
    DriftAccountResult result=self.result;self.result=nil;self.pending=nil;self.previous=nil;self.previousID=nil;self.session=nil;self.busy=NO;[self refreshAccounts];if(self.didChange)self.didChange();if(result)result(YES,success?nil:message?:NSLocalizedString(@"Sign-in failed.",nil));
}
- (Callback)authCallback{
    __weak typeof(self) weak=self;BaseAuthenticator *expected=self.pending;
    return ^(id status,BOOL success){dispatch_async(dispatch_get_main_queue(),^{
        if(!weak.busy||weak.pending!=expected)return;
        BOOL demo=success&&[status isKindOfClass:NSString.class]&&[status isEqual:@"DEMO"];
        if(success&&status&&!demo){if(weak.result)weak.result(NO,DriftAuthMessage(status));return;}
        [weak finish:success message:success?nil:DriftAuthMessage(status)];
    });};
}
- (void)select:(NSString *)identifier result:(DriftAccountResult)result{
    NSDictionary *record=DriftAccountRecord(DriftAccountDirectory(),identifier);if(!record){result(YES,NSLocalizedString(@"The account is no longer available.",nil));return;}
    if(![self begin:result])return;
    self.pending=[BaseAuthenticator loadSavedName:identifier];
    if(!self.pending){[self finish:NO message:NSLocalizedString(@"Could not read the account.",nil)];return;}
    [self.pending refreshTokenWithCallback:[self authCallback]];
}
- (void)signIn:(NSString *)kind input:(NSDictionary *)input result:(DriftAccountResult)result{
    if(![self begin:result])return;
    if([kind isEqual:@"local"]){
        NSString *name=input[@"name"];if(name.length<3||name.length>16){[self finish:NO message:NSLocalizedString(@"Username must be 3–16 characters.",nil)];return;}
        self.pending=[[LocalAuthenticator alloc]initWithInput:name];[self.pending loginWithCallback:[self authCallback]];return;
    }
    if([kind isEqual:@"third"]){
        NSString *server=input[@"server"];NSURL *url=[NSURL URLWithString:server];if(![url.scheme.lowercaseString isEqual:@"https"]||!url.host.length||url.user||url.password){[self finish:NO message:NSLocalizedString(@"Enter a valid HTTPS authentication server.",nil)];return;}
        NSString *name=input[@"name"],*password=input[@"password"];if(!name.length||!password.length){[self finish:NO message:NSLocalizedString(@"Enter your username and password.",nil)];return;}
        __weak typeof(self) weak=self;[ThirdPartyAuthenticator resolveAuthserverURL:server completion:^(NSString *resolved,NSString *metadata){
            if(!weak.busy)return;NSURL *resolvedURL=[NSURL URLWithString:resolved];if(![resolvedURL.scheme.lowercaseString isEqual:@"https"]||!resolvedURL.host.length||resolvedURL.user||resolvedURL.password){[weak finish:NO message:NSLocalizedString(@"The server did not return a secure authentication endpoint.",nil)];return;}
            weak.pending=[[ThirdPartyAuthenticator alloc]initWithInput:name];weak.pending.authData[@"password"]=password;weak.pending.authData[@"authserver"]=resolved;if(metadata.length)weak.pending.authData[@"prefetchedMetadata"]=metadata;[weak.pending loginWithCallback:[weak authCallback]];
        }];return;
    }
    if(![kind isEqual:@"microsoft"]&&![kind isEqual:@"demo"]){[self finish:NO message:NSLocalizedString(@"Unsupported account type.",nil)];return;}
    NSURL *url=[NSURL URLWithString:@"https://login.live.com/oauth20_authorize.srf?client_id=00000000402b5328&response_type=code&scope=service%3A%3Auser.auth.xboxlive.com%3A%3AMBI_SSL&redirect_url=https%3A%2F%2Flogin.live.com%2Foauth20_desktop.srf"];
    __weak typeof(self) weak=self;
    self.session=[[ASWebAuthenticationSession alloc]initWithURL:url callbackURLScheme:@"ms-xal-00000000402b5328" completionHandler:^(NSURL *callbackURL,NSError *error){dispatch_async(dispatch_get_main_queue(),^{
        if(!weak.busy)return;if(!callbackURL){[weak finish:NO message:error.code==ASWebAuthenticationSessionErrorCodeCanceledLogin?NSLocalizedString(@"Sign-in canceled.",nil):DriftAuthMessage(error)];return;}
        NSURLComponents *components=[NSURLComponents componentsWithURL:callbackURL resolvingAgainstBaseURL:NO];NSString *code=nil;for(NSURLQueryItem *item in components.queryItems)if([item.name isEqual:@"code"])code=item.value;
        if(!code.length){[weak finish:NO message:NSLocalizedString(@"Microsoft did not return an authorization code.",nil)];return;}
        weak.pending=[[MicrosoftAuthenticator alloc]initWithInput:code];[weak.pending loginWithCallback:[weak authCallback]];
    });}];self.session.prefersEphemeralWebBrowserSession=YES;self.session.presentationContextProvider=self;
    if(![self.session start])[self finish:NO message:NSLocalizedString(@"Unable to open the system sign-in sheet.",nil)];
}
- (ASPresentationAnchor)presentationAnchorForWebAuthenticationSession:(ASWebAuthenticationSession *)session{return self.controller.view.window;}
- (void)removeAccount:(NSString *)identifier result:(DriftAccountResult)result{
    if(self.busy){result(YES,NSLocalizedString(@"Wait until sign-in completes.",nil));return;}
    NSString *directory=DriftAccountDirectory();NSDictionary *record=DriftAccountRecord(directory,identifier);
    if(!record){result(YES,NSLocalizedString(@"Account no longer exists.",nil));return;}
    NSString *path=[directory stringByAppendingPathComponent:[identifier stringByAppendingPathExtension:@"json"]];NSError *error=nil;
    if(![NSFileManager.defaultManager removeItemAtPath:path error:&error]){result(YES,error.localizedDescription);return;}
    NSString *xuid=record[@"xuid"];
    if([xuid isKindOfClass:NSString.class]&&xuid.length){
        BOOL shared=NO;for(NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:nil])if([name.pathExtension isEqual:@"json"]&&[DriftAccountRecord(directory,name.stringByDeletingPathExtension)[@"xuid"] isEqual:xuid]){shared=YES;break;}
        if(!shared)[MicrosoftAuthenticator clearTokenDataOfProfile:xuid];
    }
    [[AvatarManager sharedManager] removeAvatarForAccount:identifier];
    if([getPrefObject(@"internal.selected_account") isEqual:identifier]){setPrefObject(@"internal.selected_account",@"");[BaseAuthenticator setCurrent:nil];}
    // Existing Yggdrasil invalidation; only after explicit user-confirmed sign-out.
    NSString *client=record[@"clientToken"],*access=record[@"accessToken"],*server=record[@"authserver"];
    if([client isKindOfClass:NSString.class]&&client.length&&[access isKindOfClass:NSString.class]&&access.length&&[server isKindOfClass:NSString.class]){
        NSURL *base=[NSURL URLWithString:server];if([base.scheme.lowercaseString isEqual:@"https"]&&base.host.length&&!base.user&&!base.password){
            NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[base URLByAppendingPathComponent:[base.host isEqual:@"authserver.ely.by"]?@"auth/invalidate":@"authserver/invalidate"]];
            request.HTTPMethod=@"POST";[request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];request.HTTPBody=[NSJSONSerialization dataWithJSONObject:@{@"accessToken":access,@"clientToken":client} options:0 error:nil];[[NSURLSession.sharedSession dataTaskWithRequest:request] resume];
        }
    }
    [self refreshAccounts];if(self.didChange)self.didChange();result(YES,nil);
}
@end
