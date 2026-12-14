"""Launch layout contract; UIKit typography still requires an iPhone test."""
from pathlib import Path
source = (Path(__file__).resolve().parents[1] / "Natives/SurfaceViewController.m").read_text()
overlay = source.split("- (void)setupLaunchOverlay {", 1)[1].split("PojavFirstFrameRendered", 1)[0]
for token in (
    "available.bottomAnchor constraintEqualToAnchor:self.launchCancelButton.topAnchor constant:-14",
    "available.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8",
    "centerContainer.centerYAnchor constraintEqualToAnchor:available.centerYAnchor",
    "centerContainer.heightAnchor constraintLessThanOrEqualToAnchor:available.heightAnchor",
    "self.launchCancelButton.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-10",
    "self.launchCancelButton.heightAnchor constraintEqualToConstant:44",
    "self.launchOverlayView.userInteractionEnabled = NO",
    "[self.view addSubview:self.launchCancelButton]",
    "@selector(cancelLaunch)",
    "[column addArrangedSubview:row]",
    "stepsStack.bottomAnchor constraintEqualToAnchor:centerContainer.bottomAnchor",
):
    assert token in overlay, token
assert "size.width >= 500 && size.height < 390" in source
assert source.count("[self airFitLaunchChecklist]") >= 2
for width,height in [(750,381),(812,338),(562,306),(568,320),(402,747),(430,400)]:
    rows = 4 if width >= 500 and height < 390 else 8
    # Typical single-line rows and up to two lines of current-stage text.
    content = 37+8+20+4+32+8+6+10 + rows*15 + (rows-1)*4
    cancel_top = height-10-44
    room = cancel_top-14-8
    assert content <= room, (width,height,content,room)
    assert 8+(room+content)/2 <= cancel_top-14
print("Launch checklist and Cancel layout contracts passed")
