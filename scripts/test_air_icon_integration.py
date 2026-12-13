from pathlib import Path
import sys
root=Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]; icon=(root/'Natives/IconLoader.m').read_text(); vc=(root/'Natives/DownloadViewController.m').read_text()
checks={
'visible and prefetched icon share exact size': vc.count('PLCatalogIconSize()')==2,
'prefetch never synchronously reads disk': 'fileExistsAtPath' not in icon.split('+ (void)prefetchIconWithURL:')[1].split('#pragma mark')[0],
'no blocking semaphore waits': 'dispatch_semaphore_wait' not in icon,
'old completions check request identity': 'self.requests[request.cacheKey] == request' in icon,
'cancel only exact outstanding tasks': 'getTasksWithCompletionHandler' not in icon and '[request.task cancel]' in icon,
'disk hits follow same thumbnail decoding': 'decodeImageData:data targetSize:request.targetSize' in icon,
'disk trimming is serialized and coalesced': 'diskTrimScheduled' in icon and 'DISPATCH_QUEUE_SERIAL' in icon,
'view rebinds get unique token': 'binding.token = NSUUID.UUID' in icon,
'cancelled images not allowed to fallback retry': 'isCurrentRequest:request' in icon,
'prefetch yields to visible work': 'PLIconPendingPrefetchAllowed' in icon and 'indexOfObjectPassingTest' in icon,
'foreground retries match actual catalog tab order': all(f'case {i}: table = self.{name}TableView;' in vc for i, name in enumerate(('mod', 'shader', 'resourcepack', 'datapack', 'modpack', 'world'), 1)),
'clear invalidates pre-clear disk writes': 'loader.diskGeneration++' in icon and 'request.diskGeneration == self.diskGeneration' in icon,
'cancelled active work retains its slot until completion': '[self.activeRequests removeObject:request]' not in icon.split('- (void)cancelRequest:')[1].split('- (void)cancelAllRequests')[0],
}
for k,v in checks.items():print(('PASS' if v else 'FAIL')+' '+k)
print(f'{sum(checks.values())}/{len(checks)} source-integration checks')
sys.exit(not all(checks.values()))
