"""Air chat source contracts; run without an iOS SDK."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1] / "Natives"
ai = root / "AI"
for stem in ("AIInputBarView", "AIMessageCell", "AIViewController", "AISessionListViewController",
             "AIProviderConfigViewController", "AISystemPromptEditorViewController", "AiAgent",
             "AiAPIClient", "AiSettings", "AiSafetyManager", "AiSession", "AiSessionStore"):
    source = (ai / (stem + ".m")).read_text()
    for line in source.splitlines():
        if not line.strip().startswith("//"):
            assert not re.search(r'@"[^"]*[一-鿿]', line), (stem, line)
agent = (ai / "AiAgent.m").read_text()
assert "[[AiSettings sharedSettings] systemPrompt]" in agent
assert "Use English unless" in agent and "needsUserConfirmationForPermission:" in agent
client = (ai / "AiAPIClient.m").read_text()
end = client.split("didCompleteWithError:")[1]
assert end.index("processStreamText:tail") < end.index("self.streamDone = YES")
assert end.index("flushPendingDelta") < end.index("self.onChunk = nil") < end.index("complete(result, failure)")
assert "!self.receivedToolCalls" in end and 'choice[@"message"]' in client
assert "JSONObjectWithData:self.streamData" in client
ui = (ai / "AIViewController.m").read_text()
assert "if (!hasProvider && !hasMessages)" in ui
assert "updateModelLabel" in ui.split("viewWillAppear:")[2].split("viewDidAppear:")[0]
