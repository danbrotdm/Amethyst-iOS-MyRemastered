#import "../../Natives/Drift/DriftAIViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftAICheck" reason:reason userInfo:nil];}
static UIView *Find(UIView *v,NSString *identifier){if([v.accessibilityIdentifier isEqual:identifier])return v;for(UIView *child in v.subviews){UIView *found=Find(child,identifier);if(found)return found;}return nil;}
static void Tap(UIView *v,NSString *identifier){UIControl *c=(UIControl *)Find(v,identifier);Require([c isKindOfClass:UIControl.class],[@"Missing control " stringByAppendingString:identifier]);[c sendActionsForControlEvents:UIControlEventTouchUpInside];}
DriftAIViewController *DriftAIFixture(void){
    DriftAIViewController *vc=[[DriftAIViewController alloc]initWithDark:YES liquid:YES];
    NSArray *sessions=@[@{@"id":@"performance",@"title":@"Performance help",@"date":@"Today",@"pinned":@NO},@{@"id":@"modpack",@"title":@"Modpack setup",@"date":@"Yesterday",@"pinned":@NO}];
    NSArray *providers=@[@{@"id":@"fixture-provider",@"name":@"Example provider",@"model":@"Default model",@"configured":@YES}];
    [vc applySessions:sessions providers:providers selectedProvider:@"fixture-provider"];return vc;
}
void DriftCheckAI(DriftAIViewController *vc,NSString *screen){
    UIView *v=vc.view;Require(Find(v,@"drift.ai.new")&&Find(v,@"drift.ai.session.performance"),@"New chat and actual session rows required");
    UIView *newChat=Find(v,@"drift.ai.new");[v layoutIfNeeded];Require(newChat.bounds.size.height>=44&&newChat.bounds.size.width<v.bounds.size.width*.75,@"New chat must be compact in the toolbar");
    __weak DriftAIViewController *weak=vc;__block NSString *opened=nil,*sent=nil,*target=nil;
    NSArray *messages=@[@{@"role":@"user",@"content":@"How can I improve performance in my Fabric instance?"},@{@"role":@"assistant",@"content":@"Start by checking your Java runtime, renderer and resolution. Use instance-specific settings so other profiles remain unchanged."}];
    vc.openSession=^(NSString *identifier){opened=identifier;[weak applyMessages:messages session:identifier busy:NO];};
    vc.sendMessage=^(NSString *identifier,NSString *text,DriftAIReply reply){sent=text;target=identifier;[weak applyMessages:messages session:identifier busy:YES];reply(nil);};
    vc.stopMessage=^{[weak applyMessages:messages session:@"performance" busy:NO];};
    Tap(v,@"drift.ai.session.performance");Require([opened isEqual:@"performance"],@"Conversation route must retain exact ID");
    [v layoutIfNeeded];UIView *more=Find(v,@"drift.ai.chat.more");
    Require(more.bounds.size.width>=44&&more.bounds.size.width<=45&&more.bounds.size.height>=44,@"Chat overflow must remain a compact usable control");
    UITextView *composer=(UITextView *)Find(v,@"drift.ai.message");Require([composer isKindOfClass:UITextView.class],@"Native composer expected");composer.text=@"Fixture request";Tap(v,@"drift.ai.send");
    Require([sent isEqual:@"Fixture request"]&&[target isEqual:@"performance"]&&!composer.editable,@"Send must route exact session and text, then lock composer");Tap(v,@"drift.ai.send");Require(composer.editable,@"Stop must re-enable composer");
    if([screen isEqual:@"ai-chat"])return;
    Tap(v,@"drift.ai.back");Tap(v,@"drift.ai.providers");
    vc.providerDetails=^NSDictionary *(NSString *identifier){return @{@"name":@"Example provider",@"baseURL":@"https://example.invalid",@"model":@"Default model",@"hasKey":@YES};};
    Tap(v,@"drift.ai.provider.fixture-provider");UITextField *key=(UITextField *)Find(v,@"drift.ai.field.apiKey");Require([key isKindOfClass:UITextField.class]&&key.secureTextEntry&&!key.text.length,@"Saved API key must not be projected into native UI");
    if([screen isEqual:@"ai-provider"])return;Tap(v,@"drift.ai.back");Tap(v,@"drift.ai.back");
}
