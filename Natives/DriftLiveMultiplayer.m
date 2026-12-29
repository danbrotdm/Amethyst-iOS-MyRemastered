#import "DriftLiveMultiplayer.h"
#import "TerracottaManager.h"
#import "TerracottaBridge.h"
static NSDictionary *MPField(NSString*k,NSString*t,NSString*kind,NSString*v){return @{@"key":k,@"title":t,@"kind":kind,@"value":v?:@""};}
@interface DriftLiveMultiplayer ()
@property(nonatomic,weak) DriftProfileConfigViewController*page;
@property(nonatomic,copy) NSString*player,*port,*invite,*error;
@property(nonatomic,strong) TerracottaManager*manager;
@end
@implementation DriftLiveMultiplayer
- (DriftProfileConfigViewController*)pageWithPlayer:(NSString*)player dark:(BOOL)dark{
    self.player=player.length?player:@"Player";self.port=@"";self.invite=@"";
    DriftProfileConfigViewController*page=[[DriftProfileConfigViewController alloc]initWithTitle:@"Multiplayer / LAN" dark:dark];self.page=page;__weak typeof(self)w=self;
    page.didReturn=^{if(self.didReturn)self.didReturn();};page.didOpenRoute=^(NSString*r){[w action:r];};
    page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if([k isEqual:@"port"])w.port=v;else if([k isEqual:@"invite"])w.invite=v;else{reply(@"Unsupported field.");return;}[w refresh];reply(nil);};
    // Probe availability without initiating the networking library. Initialize
    // only on an explicit Create/Join action.
    if(TerracottaBridge.isAvailable){self.manager=[TerracottaManager existingShared];[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(stateChanged:) name:TerracottaManagerStateDidChangeNotification object:nil];}
    [self refresh];return page;
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)stateChanged:(NSNotification*)note{dispatch_async(dispatch_get_main_queue(),^{[self refresh];});}
- (void)refresh{
    NSMutableArray*f=[NSMutableArray arrayWithObject:MPField(@"servers",@"Saved server list",@"route",@"Open")];TerracottaManager*m=self.manager?:[TerracottaManager existingShared];self.manager=m;
    if(!TerracottaBridge.isAvailable){[f addObject:MPField(@"unavailable",@"LAN relay library is unavailable in this installation.",@"read",@"")];}
    else{NSString*status=m.status==TerracottaStatusConnected?@"Connected":m.status==TerracottaStatusConnecting?@"Connecting…":m.status==TerracottaStatusError?@"Connection error":@"Not connected";[f addObject:MPField(@"status",@"Current session",@"read",status)];if(m.lastError.length||self.error.length)[f addObject:MPField(@"error",@"Connection message",@"read",m.lastError?:self.error)];
        if(m.status==TerracottaStatusConnected||m.status==TerracottaStatusConnecting){
            if(m.currentInviteCode.length)[f addObject:MPField(@"copy-invite",@"Room invite code",@"route",m.currentInviteCode)];
            if(m.directConnectURL.length)[f addObject:MPField(@"copy-address",@"Minecraft direct connect",@"route",m.directConnectURL)];
            for(TerracottaPlayerProfile*p in m.players)if(p.name.length)[f addObject:MPField([@"player:" stringByAppendingString:NSUUID.UUID.UUIDString],@"Player",@"read",p.name)];
            [f addObject:MPField(@"disconnect",@"Disconnect session",@"route",@"Stop")];
        }else{[f addObject:MPField(@"port",@"Open-to-LAN port",@"number",self.port)];[f addObject:MPField(@"create",@"Create room from LAN port",@"route",@"Create")];[f addObject:MPField(@"invite",@"Room invitation code",@"text",self.invite)];[f addObject:MPField(@"join",@"Join room",@"route",@"Join")];}}
    [self.page applyName:@"Start or join only when you choose. Host a Minecraft world on LAN first." fields:f];
}
- (void)action:(NSString*)route{
    if([route isEqual:@"servers"]){if(self.didOpenServers)self.didOpenServers();return;}
    if(!TerracottaBridge.isAvailable)return;TerracottaManager*m=self.manager?:[TerracottaManager existingShared];
    if([route isEqual:@"copy-invite"]&&m.currentInviteCode.length){UIPasteboard.generalPasteboard.string=m.currentInviteCode;return;}
    if([route isEqual:@"copy-address"]&&m.directConnectURL.length){UIPasteboard.generalPasteboard.string=m.directConnectURL;return;}
    if([route isEqual:@"disconnect"]){[m stopSession];[self refresh];return;}
    if(m.status==TerracottaStatusConnected||m.status==TerracottaStatusConnecting)return;
    self.error=nil;
    if([route isEqual:@"create"]){NSScanner*s=[NSScanner scannerWithString:self.port];NSInteger p;if(![s scanInteger:&p]||!s.isAtEnd||p<1||p>65535){self.error=@"Enter the port shown by Minecraft Open to LAN.";[self refresh];return;}m=TerracottaManager.shared;self.manager=m;[m initializeTerracotta];[m createRoomWithPort:(uint16_t)p inviteCode:nil playerName:self.player];}
    else if([route isEqual:@"join"]){if(!self.invite.length||![TerracottaBridge verifyRoomCode:self.invite]){self.error=@"Invalid invitation code.";[self refresh];return;}m=TerracottaManager.shared;self.manager=m;[m initializeTerracotta];if(![m joinRoomWithInviteCode:self.invite playerName:self.player])self.error=@"Invalid invitation code.";}
    [self refresh];
}
@end
