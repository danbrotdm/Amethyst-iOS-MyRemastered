from pathlib import Path
root=Path(__file__).resolve().parents[1]
def read(p): return (root/p).read_text()
a=read('Natives/Drift/DriftAppearance.m')
assert 'UIImage *DriftActionGlyph(' in a, 'Native action glyph helper missing'
assert 'UIImage *DriftLoaderArtwork(' in a
assert 'UIImage *DriftMinecraftArtwork(' in a
assert 'DriftGlyph(name,18)' in a, 'Card icon wells must be preserved'
nav=read('Natives/Drift/DriftNavigationView.m')
assert 'item.glyph.image=DriftIcon(name,YES)' in nav
profile=read('Natives/Drift/DriftProfileLibrary.m')
assert 'DriftLoaderArtwork' in profile and 'DriftMinecraftArtwork' in profile
assert 'if(!artwork[art])' in profile
picker=read('Natives/Drift/DriftLoaderPickerViewController.m')
assert 'DriftLoaderArtwork' in picker and 'DriftMinecraftArtwork' in picker
live=read('Natives/DriftLiveCatalog.m')
assert 'DriftMinecraftArtworkURL' in live and 'imageUrl' in live
assert 'DriftSetMinecraftArtwork' in read('Natives/DriftNativeRootViewController.m')
print('Drift icon routing contract passed')
