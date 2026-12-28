#import "DriftLiveDownloadCenterViewController.h"
#import "DownloadTaskManager.h"
#import "DownloadHistoryStore.h"

static NSString *Status(DownloadTaskState state){
    switch(state){
        case DownloadTaskStatePending:return NSLocalizedString(@"Pending",nil);
        case DownloadTaskStateDownloading:return NSLocalizedString(@"Downloading",nil);
        case DownloadTaskStatePaused:return NSLocalizedString(@"Paused",nil);
        case DownloadTaskStateCompleted:return NSLocalizedString(@"Completed",nil);
        case DownloadTaskStateCancelled:return NSLocalizedString(@"Cancelled",nil);
        case DownloadTaskStateFailed:return NSLocalizedString(@"Failed",nil);
    }
    return NSLocalizedString(@"Unknown",nil);
}
static NSString *DriftFormatByteCount(int64_t bytes){return [NSByteCountFormatter stringFromByteCount:MAX(0,bytes) countStyle:NSByteCountFormatterCountStyleFile];}
static BOOL Active(DownloadTaskState s){return s==DownloadTaskStatePending||s==DownloadTaskStateDownloading||s==DownloadTaskStatePaused;}
static BOOL Retryable(DownloadTaskItem *t){return t.retryHandler!=nil&&(t.maxRetryCount<=0||t.retryCount<t.maxRetryCount);}
static DriftDownloadRecord *Snapshot(DownloadTaskItem *t){
    DriftDownloadRecord *r=[DriftDownloadRecord new];r.identifier=t.taskId;r.name=t.displayName.length?t.displayName:t.resourceName;
    r.status=Status(t.state);r.progress=t.progress;r.active=Active(t.state);r.successful=t.state==DownloadTaskStateCompleted;
    r.source=t.downloadSource?:@"";r.errorMessage=t.errorInfo.localizedDescription;
    if(t.totalSize>0)r.detail=[NSString stringWithFormat:@"%@ / %@",DriftFormatByteCount(t.downloadedSize),DriftFormatByteCount(t.totalSize)];
    else if(t.downloadedSize>0)r.detail=DriftFormatByteCount(t.downloadedSize);
    if(t.totalFileCount>0)r.detail=[NSString stringWithFormat:@"%@%@%ld / %ld %@",r.detail?:@"",r.detail.length?@" · ":@"",(long)t.completedFileCount,(long)t.totalFileCount,NSLocalizedString(@"files",nil)];
    if(t.speed>0&&t.state==DownloadTaskStateDownloading)r.detail=[NSString stringWithFormat:@"%@%@%@/s",r.detail?:@"",r.detail.length?@" · ":@"",DriftFormatByteCount((int64_t)t.speed)];
    r.canPause=t.state==DownloadTaskStatePending||t.state==DownloadTaskStateDownloading;
    r.canResume=t.state==DownloadTaskStatePaused&&t.supportsResume&&(t.rawTask||!t.needsRecreate||t.retryHandler);
    r.canCancel=r.active;r.canRemove=!r.active;
    r.canRetry=(t.state==DownloadTaskStateFailed||t.state==DownloadTaskStateCancelled)&&Retryable(t);
    NSMutableArray *stages=[NSMutableArray array];for(PLTaskStage *stage in t.stages){
        NSString *title=NSLocalizedString(stage.title,nil);NSString *status=NSLocalizedString(@"Pending",nil);
        switch(stage.status){case PLTaskStageStatusRunning:status=NSLocalizedString(@"Running",nil);break;case PLTaskStageStatusCompleted:status=NSLocalizedString(@"Completed",nil);break;case PLTaskStageStatusFailed:status=NSLocalizedString(@"Failed",nil);break;case PLTaskStageStatusSkipped:status=NSLocalizedString(@"Skipped",nil);break;default:break;}
        [stages addObject:[NSString stringWithFormat:@"%@ · %@%@",title,status,stage.message.length?[NSString stringWithFormat:@" · %@",stage.message]:@""]];
    }r.stages=stages;return r;
}
static NSString *EntryString(NSDictionary *e,NSString *key){id v=e[key];return [v isKindOfClass:NSString.class]?v:@"";}
static DriftDownloadRecord *HistorySnapshot(NSDictionary *e){
    DriftDownloadRecord *r=[DriftDownloadRecord new];r.identifier=EntryString(e,@"taskId");r.name=EntryString(e,@"name");r.source=EntryString(e,@"source");r.successful=[EntryString(e,@"result") isEqualToString:@"success"];r.status=r.successful?NSLocalizedString(@"Completed",nil):NSLocalizedString(@"Failed",nil);
    id size=e[@"size"],time=e[@"time"];NSMutableArray *details=[NSMutableArray array];
    if([size isKindOfClass:NSNumber.class]&&[size longLongValue]>0)[details addObject:DriftFormatByteCount([size longLongValue])];
    if([time isKindOfClass:NSNumber.class]&&[time doubleValue]>0)[details addObject:[NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:[time doubleValue]] dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle]];
    r.detail=[details componentsJoinedByString:@" · "];return r;
}
@implementation DriftLiveDownloadCenterViewController
- (instancetype)initWithDark:(BOOL)dark{
    if((self=[super initWithDark:dark])){
        __weak typeof(self) weakSelf=self;
        self.didAct=^(DriftTransferAction action,NSString *identifier){[weakSelf dispatchAction:action identifier:identifier];};
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(taskChanged:) name:DownloadTaskManagerDidUpdateTaskNotification object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(taskChanged:) name:DownloadTaskManagerTaskCompletedNotification object:nil];
    }return self;
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self refreshFromStores];}
- (void)taskChanged:(NSNotification *)note{
    __weak typeof(self) weakSelf=self;
    dispatch_async(dispatch_get_main_queue(),^{if(weakSelf.isViewLoaded&&weakSelf.view.window)[weakSelf refreshFromStores];});
}
- (void)refreshFromStores{
    NSArray<DownloadTaskItem *> *tasks=[[DownloadTaskManager.sharedManager allTasks] sortedArrayUsingComparator:^NSComparisonResult(DownloadTaskItem *a,DownloadTaskItem *b){
        if(Active(a.state)!=Active(b.state))return Active(a.state)?NSOrderedAscending:NSOrderedDescending;
        return [b.createdDate compare:a.createdDate];
    }];
    NSMutableArray *transfers=[NSMutableArray array];for(DownloadTaskItem *t in tasks)[transfers addObject:Snapshot(t)];
    NSMutableArray *history=[NSMutableArray array];for(id e in DownloadHistoryStore.sharedStore.allEntries)if([e isKindOfClass:NSDictionary.class])[history addObject:HistorySnapshot(e)];
    [self applyTransfers:transfers history:history];
}
- (void)dispatchAction:(DriftTransferAction)action identifier:(NSString *)identifier{
    DownloadTaskManager *manager=DownloadTaskManager.sharedManager;
    DownloadTaskItem *task=[manager taskWithId:identifier];if(!task)return;
    DriftDownloadRecord *fresh=Snapshot(task);
    switch(action){
        case DriftTransferPause:if(fresh.canPause)[manager pauseTaskWithId:identifier];break;
        case DriftTransferResume:if(fresh.canResume)[manager resumeTaskWithId:identifier];break;
        case DriftTransferRetry:if(fresh.canRetry)[manager retryTaskWithId:identifier];break;
        case DriftTransferCancel:if(fresh.canCancel)[manager cancelTaskWithId:identifier];break;
        case DriftTransferRemove:if(fresh.canRemove)[manager removeTaskWithId:identifier];break;
    }
    [self refreshFromStores];
}
@end
