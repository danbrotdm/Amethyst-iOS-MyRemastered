"""Guard native policy routing and ensure launcher cannot override Minecraft language."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
launcher = (root / "Natives/JavaLauncher.m").read_text(encoding="utf-8")
java = (root / "JavaApp/src/launcher/net/kdt/pojavlaunch/PojavLauncher.java").read_text(encoding="utf-8")
# No language writes at launch: fresh profiles use Minecraft defaults, existing files keep their selection.
assert not re.search(r'MCOptionUtils\.(?:setDefault|set|remove)\s*\(\s*"lang"', java), "Minecraft language must not be forced"
# Configuration must be written for the same selected renderer before its native library can open.
game = launcher[launcher.index("int launchJVM("):]
assert "airAutoUsesMobileGlues(" in game, "Auto renderer selection ignores game version"
assert game.index("airAutoUsesMobileGlues(") < game.index("init_loadMobileGluesConfig(effectiveRenderer)")
assert game.index("init_loadMobileGluesConfig(effectiveRenderer)") < game.index('setenv("AMETHYST_RENDERER", renderer.UTF8String, 1)')
assert "NSString *renderer = effectiveRenderer;" in game
assert 'rendererPreference' in game
print("Renderer selection is resolved before config and Minecraft language remains player-controlled")
