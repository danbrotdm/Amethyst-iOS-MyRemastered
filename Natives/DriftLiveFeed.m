#import "DriftLiveFeed.h"
#import "MinecraftNewsService.h"
#import "MinecraftNewsItem.h"
#import "AnnouncementService.h"
#import "AnnouncementItem.h"
#import "Drift/DriftProfileConfigViewController.h"
#import "LauncherPreferences.h"
#import "utils.h"
#import "MarkdownParser.h"
@interface DriftLiveFeed ()
@property(nonatomic,weak) DriftFeedViewController*controller;
@property(nonatomic) BOOL announcements,dark,loading,more;
@property(nonatomic) NSInteger page;
@property(nonatomic,strong) NSMutableArray<NSDictionary*>*items;
@end
@implementation DriftLiveFeed
- (DriftFeedViewController*)pageForAnnouncements:(BOOL)announcements dark:(BOOL)dark{
    self.announcements=announcements;self.dark=dark;self.items=[NSMutableArray array];self.page=1;
    DriftFeedViewController*vc=[[DriftFeedViewController alloc]initWithTitle:announcements?@"Announcements":@"Minecraft news" dark:dark];self.controller=vc;__weak typeof(self)w=self;
    vc.didReturn=^{if(self.didReturn)self.didReturn();};vc.didRefresh=^{[w load:YES];};vc.didLoadMore=^{[w load:NO];};vc.didChoose=^(NSDictionary*item){[w detail:item];};[self load:NO];return vc;
}
- (void)load:(BOOL)refresh{
    if(self.loading)return;self.loading=YES;if(refresh){self.page=1;self.more=NO;}
    [self.controller applyItems:self.items message:@"Loading…" loading:YES more:self.more];
    if(self.announcements){AnnouncementFetchHandler completion=^(NSArray<AnnouncementItem*>*items,NSError*error){self.loading=NO;if(items)[self.items removeAllObjects];NSString*level=getPrefObject(@"general.announcement_preview_level");
        for(AnnouncementItem*x in items){NSString*summary=[level isEqual:@"title_only"]?@"":[level isEqual:@"summary"]?x.summary:x.summary.length?x.summary:x.content;[self.items addObject:@{@"id":x.announcementId?:@"",@"title":x.title?:@"Announcement",@"meta":[NSString stringWithFormat:@"%@ · %@",x.formattedDateString?:@"",x.priority?:@"normal"],@"summary":summary?:@"",@"content":x.content?:@"",@"url":x.actionURL?:@"",@"action":x.actionTitle?:@"Open link"}];}
        [self.controller applyItems:self.items message:error?(self.items.count?@"Couldn’t refresh. Showing available announcements.":@"Unable to load announcements."):self.items.count?nil:@"No announcements." loading:NO more:NO];};
        if(refresh)[AnnouncementService.sharedService forceRefreshWithCompletion:completion];else [AnnouncementService.sharedService fetchAnnouncementsWithCompletion:completion];return;
    }
    MinecraftNewsService*service=MinecraftNewsService.sharedService;NSString*language=AmeLauncherEffectiveLanguageCode();if([language hasPrefix:@"en"])service.locale=@"en-us";else if([language hasPrefix:@"zh"])service.locale=[language containsString:@"Hant"]?@"zh-tw":@"zh-cn";else service.locale=@"en-us";
    NSInteger request=self.page;
    [service fetchNewsWithPage:request pageSize:24 completion:^(NSArray<MinecraftNewsItem*>*items,NSInteger total,NSError*error){self.loading=NO;
        if(!error){if(request==1)[self.items removeAllObjects];NSMutableSet*seen=[NSMutableSet set];for(NSDictionary*d in self.items)[seen addObject:d[@"id"]];for(MinecraftNewsItem*x in items){if(!x.articleURL.length||[seen containsObject:x.articleURL])continue;[seen addObject:x.articleURL];[self.items addObject:@{@"id":x.articleURL,@"title":x.title?:@"Minecraft news",@"meta":x.formattedDateString?:@"",@"summary":x.summary?:@"",@"content":x.summary?:@"",@"url":x.articleURL,@"action":@"Read on Minecraft.net"}];}self.more=items.count>0&&request*24<total;self.page=request+1;}
        [self.controller applyItems:self.items message:error?@"Couldn’t load Minecraft news. Try Refresh.":self.items.count?nil:@"No news available." loading:NO more:self.more];}];
}
- (void)detail:(NSDictionary*)item{
    // The source supplies text and a URL, never instructions to run or execute.
    NSString*urlString=item[@"url"];NSURLComponents*c=[NSURLComponents componentsWithString:urlString];BOOL safe=[c.scheme.lowercaseString isEqual:@"https"]&&c.host.length&&!c.user.length&&!c.password.length&&(self.announcements||[MinecraftNewsService isSafeNewsLink:urlString]);
    NSString*content=item[@"content"]?:item[@"summary"]?:@"";
    NSAttributedString*body=self.announcements?[MarkdownParser parseMarkdown:content baseFont:[UIFont systemFontOfSize:15]]:[[NSAttributedString alloc]initWithString:content attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:15]}];
    DriftArticleViewController*page=[[DriftArticleViewController alloc]initWithTitle:item[@"title"]?:@"Article" subtitle:item[@"meta"]?:@"" body:body linkTitle:safe?(item[@"action"]?:@"Open article"):nil dark:self.dark];__weak typeof(self)w=self;
    page.didReturn=^{if(w.didReturnDetail)w.didReturnDetail();};
    page.didOpenLink=^{if(safe)[UIApplication.sharedApplication openURL:c.URL options:@{} completionHandler:nil];};
    if(self.didOpenDetail)self.didOpenDetail(page);
}
@end
