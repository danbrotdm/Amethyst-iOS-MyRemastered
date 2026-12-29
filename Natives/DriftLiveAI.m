#import "DriftLiveAI.h"
#import "AI/AiSessionStore.h"
#import "AI/AiProviderStore.h"
#import "AI/AiAgent.h"
#import "AI/AiAPIClient.h"
#import "AI/AiSettings.h"
#import "MarkdownParser.h"
#include <math.h>

static NSString *DriftAIText(id v){return [v isKindOfClass:NSString.class]?[v stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]:@"";}
@interface DriftLiveAI ()
@property(nonatomic,weak) DriftAIViewController *controller;
@property(nonatomic,copy,nullable) NSString *viewed,*runningSession;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,strong) AiAPIClient *testClient;
@end
@implementation DriftLiveAI
- (BOOL)isBusy{return self.runningSession.length>0;}
- (DriftAIViewController *)makeAIWithDark:(BOOL)dark liquid:(BOOL)liquid{
    DriftAIViewController *vc=[[DriftAIViewController alloc]initWithDark:dark liquid:liquid];self.controller=vc;__weak typeof(self) w=self;
    vc.createSession=^NSString *{if(w.busy)return nil;AiSession *session=[AiSessionStore.sharedStore newSession];[w refresh];return session.identifier;};
    vc.openSession=^(NSString *identifier){if(w.busy&&![w.runningSession isEqual:identifier])return;AiSession *s=[AiSessionStore.sharedStore sessionById:identifier];if(!s)return;w.viewed=s.identifier;[AiSessionStore.sharedStore setLastActiveSessionId:s.identifier];[w refreshMessages];};
    vc.deleteSession=^(NSString *identifier){if(w.busy)return;AiSession *s=[AiSessionStore.sharedStore sessionById:identifier];if(s)[AiSessionStore.sharedStore deleteSession:s];[w refresh];};
    vc.renameSession=^(NSString *identifier,NSString *title){if(w.busy)return;AiSession *s=[AiSessionStore.sharedStore sessionById:identifier];if(s&&title.length){s.title=title;[AiSessionStore.sharedStore updateSession:s];[w refresh];}};
    vc.pinSession=^(NSString *identifier,BOOL pinned){if(w.busy)return;AiSession *s=[AiSessionStore.sharedStore sessionById:identifier];if(s){s.pinned=pinned;[AiSessionStore.sharedStore updateSession:s];[w refresh];}};
    vc.selectProvider=^(NSString *identifier){if(w.busy)return;AiProvider *p=[AiProviderStore.sharedStore providerById:identifier];if(p)AiProviderStore.sharedStore.selectedProvider=p;[w refresh];};
    vc.sendMessage=^(NSString *identifier,NSString *text,DriftAIReply reply){[w send:text session:identifier reply:reply];};
    vc.stopMessage=^{[w stop];};
    vc.openSafety=^{if(w.openSafety)w.openSafety();};
    vc.formatMessage=^NSAttributedString *(NSString *text){return AiSettings.sharedSettings.markdownEnabled?[MarkdownParser parseMarkdown:text]:[[NSAttributedString alloc]initWithString:text];};
    vc.providerDetails=^NSDictionary *(NSString *identifier){AiProvider *p=[AiProviderStore.sharedStore providerById:identifier];return p?@{@"name":p.name?:@"",@"baseURL":p.baseURL?:@"",@"model":p.model?:@"",@"hasKey":@(p.apiKey.length>0),@"temperature":@(p.temperature),@"maxTokens":@(p.maxTokens),@"contextWindow":@(p.contextWindow)}:nil;};
    vc.saveProvider=^(NSString *identifier,NSDictionary *values,DriftAIReply reply){[w saveProvider:identifier values:values reply:reply];};
    vc.testProvider=^(NSString *identifier,NSDictionary *values,DriftAIReply reply){[w testProvider:identifier values:values reply:reply];};
    vc.deleteProvider=^(NSString *identifier){if(w.busy||w.testClient)return;AiProvider *p=[AiProviderStore.sharedStore providerById:identifier];if(p)[AiProviderStore.sharedStore deleteProvider:p];[w refresh];};
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(messagesChanged:) name:@"AiSessionMessagesDidChangeNotification" object:nil];[self refresh];return vc;
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)refresh{
    NSDateFormatter *formatter=[NSDateFormatter new];formatter.dateStyle=NSDateFormatterShortStyle;formatter.timeStyle=NSDateFormatterNoStyle;
    NSArray *ordered=[AiSessionStore.sharedStore.sessions sortedArrayUsingComparator:^NSComparisonResult(AiSession *a,AiSession *b){if(a.pinned!=b.pinned)return a.pinned?NSOrderedAscending:NSOrderedDescending;return [b.updatedAt compare:a.updatedAt];}];
    NSMutableArray *sessions=[NSMutableArray array],*providers=[NSMutableArray array];for(AiSession *s in ordered)if(s.identifier.length)[sessions addObject:@{@"id":s.identifier,@"title":s.title?:@"Chat",@"date":s.updatedAt?[formatter stringFromDate:s.updatedAt]:@"",@"pinned":@(s.pinned)}];
    for(AiProvider *p in AiProviderStore.sharedStore.providers)if(p.identifier.length)[providers addObject:@{@"id":p.identifier,@"name":p.name?:@"",@"model":p.model?:@"",@"configured":@(p.baseURL.length>0&&p.model.length>0)}];
    [self.controller applySessions:sessions providers:providers selectedProvider:AiProviderStore.sharedStore.selectedProvider.identifier];[self refreshMessages];
}
- (void)refreshMessages{
    AiSession *s=[AiSessionStore.sharedStore sessionById:self.viewed?:@""];if(!s)return;NSMutableArray *messages=[NSMutableArray array];
    for(AiMessage *m in s.messages){if([m.role isEqual:@"system"])continue;NSString *content=m.content?:@"";
        if(m.isToolCall)content=[NSString stringWithFormat:@"%@%@%@",content,content.length?@"\n":@"",m.toolName.length?[NSString stringWithFormat:@"Tool: %@",m.toolName]:@"Tool request"];
        else if(m.isToolResult)content=[NSString stringWithFormat:@"%@%@%@",m.toolSucceeded?@"✓ ":@"! ",m.toolName.length?[m.toolName stringByAppendingString:@": "]:@"",content];
        [messages addObject:@{@"role":m.role?:@"assistant",@"content":content,@"streaming":@(m.streaming)}];
    }
    [self.controller applyMessages:messages session:s.identifier busy:[self.runningSession isEqual:s.identifier]];
}
- (void)messagesChanged:(NSNotification *)n{
    AiSession *s=n.object;if([s isKindOfClass:AiSession.class]&&[s.identifier isEqual:self.viewed])[self refreshMessages];
}
- (void)send:(NSString *)text session:(NSString *)identifier reply:(DriftAIReply)reply{
    AiSession *s=[AiSessionStore.sharedStore sessionById:identifier];AiProvider *p=AiProviderStore.sharedStore.selectedProvider;
    if(self.busy||self.testClient){reply(@"Wait for the current request to finish.");return;}
    if(!s||!p||!p.baseURL.length||!p.model.length||!text.length){reply(@"Choose a configured provider and chat first.");return;}
    // Preserve exact active provider identity and endpoint while the request is running.
    AiProvider *snapshot=[AiProvider providerWithDictionary:p.toDictionary];NSUInteger generation=++self.generation;self.runningSession=s.identifier;self.viewed=s.identifier;
    if(!s.messages.count){s.title=[AiSessionStore autoTitleForMessage:text];[AiSessionStore.sharedStore updateSession:s];}
    [AiSessionStore.sharedStore setLastActiveSessionId:s.identifier];__weak typeof(self) w=self;
    [AiAgent.sharedAgent sendUserMessage:text session:s provider:snapshot streaming:YES chunkHandler:^(__unused NSString *partial){if(w.generation==generation)[w refreshMessages];} completionHandler:^(NSError *error){
        if(w.generation!=generation)return;w.runningSession=nil;[w refresh];reply(error.localizedDescription);
    }];[self refresh];
}
- (void)stop{
    if(!self.busy)return;NSString *identifier=self.runningSession;self.generation++;[AiAgent.sharedAgent stopCurrent];self.runningSession=nil;
    AiSession *s=[AiSessionStore.sharedStore sessionById:identifier];for(AiMessage *m in s.messages.copy)if(m.streaming){m.streaming=NO;if(!m.content.length&&!m.isToolCall)[s.messages removeObject:m];}
    if(s)[AiSessionStore.sharedStore updateSession:s];[self refresh];
}
- (AiProvider *)provider:(NSString *)identifier values:(NSDictionary *)values error:(NSString **)error{
    AiProvider *existing=identifier.length?[AiProviderStore.sharedStore providerById:identifier]:nil;
    if(identifier.length&&!existing){*error=@"The provider no longer exists.";return nil;}
    NSString *name=DriftAIText(values[@"name"]),*base=DriftAIText(values[@"baseURL"]),*model=DriftAIText(values[@"model"]);NSURL *url=[NSURL URLWithString:base];
    BOOL secure=[url.scheme.lowercaseString isEqual:@"https"],local=[@[@"localhost",@"127.0.0.1",@"::1"] containsObject:url.host.lowercaseString?:@""]&&[url.scheme.lowercaseString isEqual:@"http"];
    if(!name.length||!model.length||!url.host.length||url.user||url.password||url.query||url.fragment||(!secure&&!local)){*error=@"Enter a valid name, model and HTTPS endpoint (HTTP is allowed for loopback Ollama).";return nil;}
    NSScanner *max=[NSScanner scannerWithString:DriftAIText(values[@"maxTokens"])],*context=[NSScanner scannerWithString:DriftAIText(values[@"contextWindow"])];NSInteger maxTokens=0,contextWindow=0;double temp=[values[@"temperature"] doubleValue];
    if(![max scanInteger:&maxTokens]||!max.isAtEnd||![context scanInteger:&contextWindow]||!context.isAtEnd||maxTokens<=0||contextWindow<=0||!isfinite(temp)||temp<0||temp>2){*error=@"Enter valid positive token limits and temperature.";return nil;}
    AiProvider *candidate=existing?[AiProvider providerWithDictionary:existing.toDictionary]:[AiProvider new];candidate.name=name;candidate.baseURL=base;candidate.model=model;candidate.maxTokens=maxTokens;candidate.contextWindow=contextWindow;candidate.temperature=temp;
    NSString *key=DriftAIText(values[@"apiKey"]);if([values[@"clearKey"] boolValue])candidate.apiKey=@"";else if(key.length)candidate.apiKey=key;return candidate;
}
- (void)saveProvider:(NSString *)identifier values:(NSDictionary *)values reply:(DriftAIReply)reply{
    if(self.busy||self.testClient){reply(@"Wait until the current request finishes.");return;}
    NSString *error=nil;AiProvider *p=[self provider:identifier values:values error:&error];if(!p){reply(error);return;}
    if(identifier.length)[AiProviderStore.sharedStore updateProvider:p];else [AiProviderStore.sharedStore addProvider:p];
    AiProviderStore.sharedStore.selectedProvider=p;[self refresh];reply(nil);
}
- (void)testProvider:(NSString *)identifier values:(NSDictionary *)values reply:(DriftAIReply)reply{
    if(self.busy||self.testClient){reply(@"Wait until the current request finishes.");return;}
    NSString *error=nil;AiProvider *p=[self provider:identifier values:values error:&error];if(!p){reply(error);return;}
    // Explicit Test connection only; no credentials printed, no tools or prior chat sent.
    self.testClient=[AiAPIClient new];__weak typeof(self) w=self;[self.testClient testConnectionWithProvider:p completion:^(__unused NSString *message,NSError *e){w.testClient=nil;reply(e.localizedDescription);}];
}
@end
