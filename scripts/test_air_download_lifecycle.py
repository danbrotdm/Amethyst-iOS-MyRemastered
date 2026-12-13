"""Source-level regression guards for the NSURLSession integration (no Apple SDK needed)."""
import pathlib
import sys
root = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parents[1]
src = (root / "Natives/PLDownloadClient.m").read_text()
hdr = (root / "Natives/PLDownloadClient.h").read_text()
def method(sig, end):
    pos = src.index(sig, src.index("@implementation PLDownloadClient\n"))
    return src[pos:src.index(end, pos + len(sig))]
pause = method("- (void)pauseOperation:", "- (void)resumeOperation:")
resume = method("- (void)resumeOperation:", "- (void)cancelOperation:")
cancel = method("- (void)cancelOperation:", "#pragma mark - 状态机")
start = method("- (void)startAttemptForOperation:", "- (void)handleTaskCompletion:")
finish = method("- (void)handleTaskCompletion:", "- (void)handleAttemptFailureForOperation:")
stage = method("didFinishDownloadingToURL:(NSURL *)location {", "- (void)URLSession:")
assert "pauseInFlight = YES" in pause and "settlePauseForOperation:op task:pausedTask resumeData:resumeData" in pause
assert "if (op.pauseInFlight)" in resume
assert "takeOperationForTask:op.currentTask" in cancel and "op.pauseInFlight = NO" in cancel
assert "op.currentTask || op.pauseInFlight" in start
assert "removeResumeDataForOperation:op" in start
assert finish.index("op.currentTask != task") < finish.index("op.pendingPartPath")
assert "if (op.pauseInFlight)" in finish and "op.state != PLDownloadOperationStateRunning" in finish
assert "dispatch_sync(self.stateQueue" in stage
assert stage.index("op.currentTask != downloadTask") < stage.index("op.pendingDownloadError")
assert "op.state != PLDownloadOperationStateRunning || op.pauseInFlight" in stage
assert src.count("op.state != PLDownloadOperationStateRunning || op.pauseInFlight") >= 3
assert "self.operations[@(task.taskIdentifier)]" in src
assert "return op.partPath;" in src
assert "atomic, readonly, assign" in hdr
assert "PLDownloadHasValidation(op.request)" in src
assert "PLDownloadZipTailHasEOCD" in src
print("Download lifecycle source guards passed")
