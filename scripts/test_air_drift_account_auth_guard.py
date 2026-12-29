"""Regression guard: a missing Microsoft keychain record cannot report refresh success."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]
source = (root / 'Natives/authenticator/MicrosoftAuthenticator.m').read_text()
refresh = source.split('- (void)refreshTokenWithCallback:(Callback)callback {',1)[1].split('- (BOOL)saveChanges',1)[0]
missing = re.search(r'if\s*\(!self\.tokenData\)\s*\{(.*?)\n\s*\}', refresh, re.S)
assert missing and 'callback(nil, YES)' not in missing.group(1) and re.search(r'callback\(.*?,\s*NO\);',missing.group(1),re.S), 'Missing tokens must terminate with authentication failure'
print('Missing Microsoft keychain credentials cannot falsely report refresh success')
