"""Source guards for the layout integration (UIKit rendering must be tested on-device)."""
from pathlib import Path
import sys
root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
home = (root / "Natives/LauncherNewsViewController.m").read_text()
prefs = (root / "Natives/PLPrefTableViewController.m").read_text()
catalog = (root / "Natives/DownloadViewController.m").read_text()
assert "PLAirHomeUsesTwoRows(width, MAX(560.0, required))" in home
assert "self.homeEditing || PLAirHomeUsesTwoRows" in home
assert "[self.headerActionRow removeFromSuperview]" in home
assert "[self.headerRows addArrangedSubview:self.headerActionRow]" in home
assert "[self.headerPrimaryRow insertArrangedSubview:self.headerActionRow atIndex:2]" in home
assert "[self.topbarDownloadCenterPill addSubview:self.topbarDownloadBadgeLabel]" in home
assert "self.headerActionRow.hidden = hidden" in home
assert "self.topbarDownloadCenterPill.accessibilityValue = progress" in home
assert "PLAirHomeLaunchWidth(safeWidth)" in home
assert "norightLaunchCapsule.centerXAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerXAnchor" in home
assert "kNoRightCapsuleHeight = 44.0" in home
assert "PLAirPreferenceAccessoryWidth(CGRectGetWidth(self.bounds))" in prefs
assert prefs.count("PLAirPreferenceAccessoryWidth(cell.bounds.size.width), 44") == 2
assert "cell.bounds.size.width / 2.1" not in prefs
assert "self.tableView.rowHeight = UITableViewAutomaticDimension" in prefs
assert prefs.count("cell.textLabel.adjustsFontSizeToFitWidth = NO") == 2
assert "PLAirCatalogSidebarWidth(width, height, index == 0)" in catalog
assert "activateConstraints:self.sidebarContentConstraints" in catalog
assert "deactivateConstraints:self.sidebarContentConstraints" in catalog
assert "self.filterButtonWidthConstraint.constant = filterWidth" in catalog
assert "self.tabSegment.widthAnchor constraintGreaterThanOrEqualToConstant:segmentWidth * self.tabSegment.numberOfSegments" in catalog
assert "scroll.contentLayoutGuide" in catalog
assert "self.downloadButton.widthAnchor constraintEqualToConstant:44" in catalog
assert "self.downloadButton.heightAnchor constraintEqualToConstant:44" in catalog
assert "self.tagsStack.topAnchor constraintEqualToAnchor:self.descLabel.bottomAnchor" in catalog
assert catalog.count("rowHeight = 76") == 6
assert "if (tag.hidden != hidden) tag.hidden = hidden" in catalog
assert "self.descLabel.accessibilityValue = [categoryNames componentsJoinedByString" in catalog
menu = catalog[catalog.index("- (void)showFilterOptions {"):catalog.index("- (void)showGameVersionPicker {")]
for method in ("sidebarModrinthClicked:nil", "sidebarCurseforgeClicked:nil", "showGameVersionPicker", "showSortOptions", "showModLoaderPicker", "resetFilters", "openImportModpackView", "openCurseForgeAPIKeySettings"):
    assert method in menu, method
for name in ("Version", "Sort", "Loader"):
    assert f"(self.filterSidebarContainer.hidden || self.sidebar{name}Button.hidden) ? self.filterButton" in catalog
assert "PLAirHomeColumns(safeWidth" in home
assert "if (C == 1)" in home and "verticalGroupWithLayoutSize:size subitems:items" in home
assert "messageAboveAction.active = !self.actionButton.hidden" in home
assert "[cell updateActionLayout]" in home
assert "summaryLabel.bottomAnchor constraintLessThanOrEqualToAnchor:self.placeholderLabel.topAnchor" in home
assert "showsValue" in prefs and "cellValueStacked" in prefs
assert "if (!showsValue)" in prefs
hero = (root / "Natives/LauncherPreferencesViewController.m").read_text()
assert "iconView.topAnchor constraintGreaterThanOrEqualToAnchor:heroCard.topAnchor" in hero
assert "self.heroCard.superview != header" in hero
assert "systemLayoutSizeFittingSize:CGSizeMake(width, 0)" in hero
assert "self.versionFilterScrollView.hidden = (index != 0)" in catalog
assert "self.versionFilterSegment.widthAnchor constraintGreaterThanOrEqualToConstant:segmentWidth * self.versionFilterSegment.numberOfSegments" in catalog
print("Air UI fit source checks passed")
