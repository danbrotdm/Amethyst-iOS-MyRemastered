from pathlib import Path
root = Path(__file__).resolve().parents[1] / 'Natives'
launcher = (root/'JavaLauncher.m').read_text()
assert launcher.index('removeObjectForKey:airGLKey') < launcher.index('int saved = (int)[history integerForKey:airGLKey]')
assert 'if (!pick && airAvailableGL)' in launcher
download = (root/'PLDownloadClient.m').read_text()
assert 'status != 408 && status != 425 && status != 429' in download
assert download.index('if (!permanent && op.retryCount') < download.index('op.urlIndex++;')
assert '@"AirHTTPStatus": @(statusCode)' in download
chat = (root/'AI/AiAPIClient.m').read_text()
assert 'hasSuffix:@"/chat/completions"' in chat and 'parts.percentEncodedPath' in chat
assert 'if (self.streamFailure) failure = self.streamFailure;' in chat
assert 'CGRectIntersection(self.view.bounds, converted)' in (root/'AI/AIViewController.m').read_text()
