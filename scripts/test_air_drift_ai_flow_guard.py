"""Source guard matching cancellation ordering and credential-preserving provider edits."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
agent=(root/'Natives/AI/AiAgent.m').read_text()
stop=agent.split('- (void)stopCurrent {',1)[1]
assert stop.index('self.closePendingToolResults()') < stop.index('self.flowGeneration++')
for weak in ('strongSelf','ss2','ss3','ss4'):
    assert f'{weak}.flowGeneration != generation' in agent, f'Missing stale callback fence: {weak}'
assert 'Stopped waiting for this tool.' in agent
provider=(root/'Natives/DriftLiveAI.m').read_text()
details=provider.split('vc.providerDetails=',1)[1].split('vc.saveProvider=',1)[0]
assert '@"hasKey"' in details and '@"apiKey":' not in details
assert 'else if(key.length)candidate.apiKey=key;' in provider
print('AI stop closes outstanding results before invalidating old callbacks; provider secrets remain private')
