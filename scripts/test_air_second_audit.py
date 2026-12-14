"""Guard changes to instance identity, verified completion and JIT presentation."""
from pathlib import Path
import sys
import tempfile
import os

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
def src(name): return (root / "Natives" / name).read_text()
dirs = src("LauncherPrefGameDirViewController.m")
dl = src("MinecraftResourceDownloadTask.m")
panel = src("LauncherRightPanelViewController.m")
catalog = src("DownloadViewController.m")
assert 'rename(tempPath.fileSystemRepresentation, lasmPath.fileSystemRepresentation)' in dirs
assert 'removeItemAtPath:lasmPath' not in dirs
assert dirs.index('rename(tempPath.fileSystemRepresentation') < dirs.index('setPrefObject(@"general.game_directory", name)')
assert 'AmeGameLandscapeLockActive()' in dirs and 'DownloadTaskStatePaused' in dirs
assert 'self.array indexOfObject:name' in dirs
assert 'self.array[indexPath.row]' not in dirs[dirs.index('// Calculate the size'):dirs.index('if ([getPrefObject', dirs.index('// Calculate the size'))]
assert dl.count('getenv("POJAV_GAME_DIR")') == 1 and 'self.gameDirectory = gameDir ? [@(gameDir) stringByResolvingSymlinksInPath]' in dl
assert panel.count('gameDir ? [@(gameDir) stringByResolvingSymlinksInPath]') == 2
assert 'AirCatalogProgressContext' not in catalog
assert 'item.rawTask != self.downloadTask' in catalog
assert 'item.state == DownloadTaskStateCompleted' in catalog
assert 'self.jitPrompt != alert' in panel and 'host.isBeingDismissed' in panel
assert 'attemptsRemaining - 1' in panel
# Exercise replace-via-sibling-link semantics on the host, including a failed rename.
def check_link_replacement(directory):
    # Darwin's temporary directory can be under /var, which aliases /private/var.
    # Compare canonical identities, not the spelling of the parent path.
    root = directory.resolve(strict=True)
    a, b = root / "a", root / "b"
    a.mkdir(); b.mkdir()
    link, temp = root / "current", root / "temporary"
    link.symlink_to(a, target_is_directory=True)
    temp.symlink_to(b, target_is_directory=True)
    try:
        os.replace(root / "missing", link)
    except FileNotFoundError:
        pass
    else:
        raise AssertionError("Replacing with a nonexistent source unexpectedly succeeded")
    assert link.resolve(strict=True) == a
    pinned = link.resolve(strict=True)
    os.replace(temp, link)
    assert link.resolve(strict=True) == b and pinned == a
    assert not temp.is_symlink()

with tempfile.TemporaryDirectory() as directory:
    parent = Path(directory)
    direct = parent / "direct"
    direct.mkdir()
    check_link_replacement(direct)
    real = parent / "physical"
    real.mkdir()
    alias = parent / "alias"
    alias.symlink_to(real.resolve(strict=True), target_is_directory=True)
    check_link_replacement(alias)
print("Instance identity, atomic replacement, terminal catalog and bounded JIT prompt guards passed")
