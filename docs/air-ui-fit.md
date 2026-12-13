# Air: fit and finish

## Design pass one
Preserve the existing semantic UIKit palette: Graphite (#1C1C1E), Mist (#F2F2F7), Slate (#AEAEB2), Air Blue (#0A84FF), Neutral (#39393D). Keep the existing system accent, native glass, background manager, icons, tab bar and wallpaper settings. Use system type with a clearer hierarchy (18pt home heading, 12pt toolbar labels, 15pt resource title, 12pt description); settings keep the native table styles. No new decorative content.

Wide home:
    [ Home      JIT status   Execute JAR   Version   Downloads   Customize ]
    [                         existing customizable cards                  ]
                             [ Launch Game ]
Narrow home:
    [ Home           JIT status             Customize icon ]
    [ Execute JAR  | Choose version | Downloads             ]
    [                       existing cards                  ]
                             [ Launch Game ]
Settings: native grouped rows, readable wrapped labels and appropriately sized controls.
Catalog: keep the filter sidebar on roomy screens, use the same filter actions in a system sheet on narrow/short screens, and preserve artwork. A scrollable native segmented category bar avoids clipped labels. Increase download target and reserve a separate line for category chips. Keep status and retry from the previous design commit.

## Critique before implementation
Do not edit the legacy right panel: current home moves its actions to the visible toolbar. A fixed orientation rule fails in iPad split view; measure safe usable width instead. A two-row toolbar costs vertical space only where necessary, and edit mode must collapse the unused action row. A hard-coded preference accessory width calculated before layout fails after rotation; recompute from actual cell bounds. Category chips must not force a resource description to negative width; hide only overflow chips in narrow rows, retaining resource metadata and its details screen. Aim for 44pt action hit areas rather than enlarging every decorative glyph. Preserve safe area, navigation, launch actions, and wallpaper glass effects. No runtime or signing changes.

Apple UIKit stack view guidance: https://developer.apple.com/documentation/uikit/uistackview (hidden arranged views do not occupy layout space; stack views adapt to available size).

## Verification
- Portable layout policy covers row widths from 160 to 1400pt, safe-area launch width, localized header thresholds, and compact vs roomy catalog viewports.
- Source guards verify the layout is connected to actual UIKit controls, filter actions and correct popover anchors; earlier catalog, icon, download and wallpaper checks remain in the suite.
- Native acceptance (requires a signed iOS build): rotate iPhone 16 Pro on home, in edit mode, and on settings slider rows; inspect long localization, portrait and landscape safe areas; test each compact filter action and wide sidebar; navigate all seven categories, refresh results, and confirm long titles, chips, download targets and wallpaper glass styling. Test iPad split view and larger text. Source checks do not substitute for UIKit rendering.
