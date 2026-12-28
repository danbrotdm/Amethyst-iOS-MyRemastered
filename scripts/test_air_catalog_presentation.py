"""Source-level guards for Air's native catalog presentation."""
from pathlib import Path
import sys

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
source = (root / "Natives/DownloadViewController.m").read_text()
def method(signature, next_signature):
    start = source.index(signature, source.index("@implementation DownloadViewController"))
    return source[start:source.index(next_signature, start + len(signature))]

status = method("- (void)setupEmptyLabel {", "- (void)retryVisibleCatalog {")
assert "UIButtonTypeSystem" in status and "heightAnchor constraintGreaterThanOrEqualToConstant:44" in status
assert "@selector(retryVisibleCatalog)" in status
assert "filterSidebarContainer.trailingAnchor" in status
assert "driftResultsTop.topAnchor" in status
assert "driftResultsTop.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor" in source
assert "driftResultsTop.topAnchor constraintEqualToAnchor:filters.bottomAnchor" in source
assert "adjustsFontForContentSizeCategory = YES" in status
assert "UITapGestureRecognizer" not in status
assert "UIAccessibilityIsReduceMotionEnabled()" in source
assert "retryMinHeight.priority = UILayoutPriorityRequired - 1" in status
assert "reloadRowsAtIndexPaths:@[footer]" not in source
restore = method("- (void)restoreCatalogStatusForTab:", "#pragma mark - Source Switch")
assert "if (self.tabSegment.selectedSegmentIndex != index" in restore
assert "showCatalogMessage:failure retry:YES" in restore
assert "retry:NO" in restore
assert "if (count > 0) return;" in restore
assert source.count("[strongSelf restoreCatalogStatusForTab:") >= 12
for name in ("mod", "shader", "modpack", "resourcepack", "datapack", "world"):
    assert f"self.{name}List.count + (self.{name}List.count > 0 &&" in source
assert "UITableViewCellStyleSubtitle" in source
assert "cell.detailTextLabel.text = loading ? nil : failure" in source
assert "self.catalogStatusView.hidden = YES" in source
assert "self.catalogRetryButton.hidden = !retry" in source
assert "[strongSelf showError:message];" not in source[source.index("- (void)loadModList {"):source.index("- (void)searchWorlds:")]
print("Catalog UI presentation source checks passed")
