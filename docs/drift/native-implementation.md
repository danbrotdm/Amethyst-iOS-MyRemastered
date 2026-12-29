# Drift V12 native implementation

Design reference: [Drift V12 Final](Drift-V12-Final.html). This HTML is a self-contained design prototype, never a runtime WebView or a source of accounts, versions, download tasks, settings, or game data.

Approved design: scenic Home, matched selector/Play widths and recent instances; five native destinations and a labelled landscape rail; one Download Center entry in the Downloads tab; aligned compact account actions, single instance creation entry, consistent safe padding and solid list rows. Browser prototype verification: 114 screens × 24 device/orientation cases, 29 sheets × 24 cases, 216 long-name/theme stress cases (3,648 checks; no measured geometry violations). This is not an iOS SDK or device test.

Implementation constraints:
- Keep iOS 14 compatibility; use existing UIKit and availability-gated glass helpers. Do not replace Java, JIT, downloads, account, profile, saves, or user-customized background functionality with sample data.
- Respect real safe areas; relax only the mirrored non-camera notch inset when physical side is positively determined, not on unknown/windowed/external routes.
- Drift is the sole visible launcher Home; no legacy widgets fallback. Keep user preferences and saves intact, and expose background customization through the existing native settings.
- Preserve original selection and launch actions via the existing right panel state/action routing. Do not show a second launch panel or a duplicate Download Center in Home.
- Keep a single compact Download Center action attached to Downloads, real task list/filter/history, and native UI touch targets at least 44pt.
- Do not force push. Base: Build #25 cc327a320851d6d356586c53ca8300a538910a49; unpublished functional fixes from the separate Work conversation are not in this checkout. Merge such fixes independently.
- Run portable preflight; Xcode build and device tests remain separate requirements.

## Work plan

1. Geometry policy and native landscape rail (PLAirLayoutPolicy, AmeRootTabController). Test left/right/unknown insets, compact sizes and labels, containment.
2. Home (LauncherNewsViewController). New adaptive native stacks and default scenic asset; real profile state, existing launch/JIT/account actions; background customization via menu (no legacy UI).
3. Catalog (DownloadViewController, VersionCardCell). One top-right download button, safe header/search/category reflow, no side filter column, existing filter and download semantics.
4. Account, instances, AI, settings and download tasks: align the existing UIKit screens with compact actions and consistent spacing; preserve navigation and data providers.
5. Run all portable tests and inspect source diffs; validate UIKit via CI and a focused iPhone pass. No claim that every source-backed screen exactly matches HTML before native inspection.

### Dec 29 approved refinements

The reference HTML now contains Kohler's approved complete adaptive interactive review (normalized line endings and historical comparison galleries omitted; delivered Library preview retains them), not a runtime WebView. The native implementation reuses the real UIKit shell, UIGlassEffect on iOS 26+, and original launch/account/download/resource routes. It uses camera-side-safe rail spacing, identical Home components in both orientations with left-aligned JIT/runtime metadata, smaller line glyphs and tinted setting icon wells, compact AI action, selectable instance artwork persisted atomically with the profile, directional scroll masks, and sampled custom-image contrast. For animated wallpaper use a conservative fixed contrast floor rather than decoding each video frame. Preserve original profile IDs, file directories, theme, and opacity/blur preferences. Reduce Motion and Reduce Transparency remain respected. Native simulator and package checks gate the actual compiled IPA.
