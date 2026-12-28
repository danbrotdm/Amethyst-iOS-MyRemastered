# Air Drift V12 Native Replacement Implementation Plan

> Execute in separate branch without releasing intermediate layouts. Native production views are the only rendering source in visual checks.

**Goal:** Replace the complete launcher presentation with the approved V12 visual system and keep all existing functional services intact.

**Architecture:** Dedicated Drift shell and presentation components, native UIKit content. Extract data/action logic from UI-coupled controllers only as needed; use existing services directly where exposed. A single navigation router owns visible launcher routes and retains the launch coordinator independent of legacy markup. An isolated native screenshot runner uses the exact production components (fixture data only in tests).

**Tech Stack:** Objective-C UIKit, CMake, Xcode 26+, portable C/Python and simulator assertions.

**Spec:** docs/superpowers/specs/2026-12-28-drift-native-rebuild-design.md

## Global constraints
- iOS 14 minimum; genuine public UIGlassEffect on compatible OS with system fallback.
- V12 is source of truth, no old UI/theme selector. No changes to Minecraft renderer/HUD, game data or application identity.
- No app package compile until route coverage and native visual verification pass; no dummy/sample data in release.
- All existing core preflight tests remain intact unless an assertion intentionally describes removed legacy presentation; replace that assertion with stronger new behavior coverage, never simply delete.
- User did not request parallel agents or a new Work chat.

## Review focus
- Rotation across both camera sides, small device, unknown safe area, readable portrait dock.
- Signed-out, missing JIT, one/default or no selected instance, long/localized profile names.
- Async download failure/pause/retry; count and status from real manager.
- Account sign-in, selection and return; no exposed credentials and no destructive default.
- Navigation from deep links and game return; restore correct root/stack without losing session or preference data.

## 1. Inventory and baseline
- [x] Verify #26 exact branch head and isolated clean worktree.
- [x] Portable preflight baseline 36/36.
- [ ] Export all 114 prototype routes and all setting definitions from V12; classify each mapped production screen/service and account for app-only actions. A route without real implementation is a blocker, not a placeholder.
- [ ] Confirm screenshot runner can render actual UIKit production components, not HTML screenshots.
- [ ] Preserve source-level rollback via #26 commit.

## 2. Shared layout and material
Files: Natives/Drift/DriftLayout.h (portable layout math), DriftAppearance.h/.m (shared UIKit colors, font, materials), DriftNavigationView.h/.m (five explicit dock/rail targets), DriftComponents.h/.m (row, card, toolbar, primary button, profile tile).
- [ ] Test layout at 402x874, 874x402 both notch sides, 320x568, 568x320, 440x956, iPad/windowed and unknown orientation. Rectangles must fit, min target >=44pt, dock icons vertically stacked, labels readable, two-column threshold 680pt.
- [ ] Build layout math and shared visual primitives from V12's exact final CSS, not old geometry defaults. Use native full-opacity effect views with contentView hierarchy and availability guards.
- [ ] Validate screenshot comparisons with same sample fixtures as V12: geometry, content alignment, title/icon contrast and fresh real Liquid Glass. Record allowed differences (native material and system UI only).

## 3. Home and root replacement
Files: Natives/Drift/DriftRootViewController.h/.m, DriftHomeViewController.h/.m; Natives/SceneDelegate.m; launch coordinator extracted from LauncherRightPanelViewController.m.
- [ ] Build complete full-screen navigation shell; root appearance must not instantiate legacy menu/split or card-layout views. Router preserves all five tab stacks, orientation and language/theme changes; support iPad and external display where appropriate.
- [ ] Real profile selector rows and launch state trace PLProfiles and existing launch logic. Test selected profile identity, signed-out launch, disabled launch, JIT menu and route on game exit. New core coordinator keeps account/launch state without building hidden old panels for UI state.
- [ ] Compare native screenshot to V12 Home in both orientations using same fixture; verify against Kohler's #26 screenshots (no horizontal dock labels, no grey icons, no framed art, aligned selector/Play).
- [ ] Do not activate new root in release until all later screens are complete.

## 4. Downloads + installation
Files: Natives/Drift/DriftCatalogViewController.m, DriftDownloadCenterController.m, DriftInstallViewController.m; service interfaces from DownloadTaskManager, ModService, ShaderService, ResourcePackService, DataPackService and installer/; extract catalog query logic from DownloadViewController.
- [ ] Test category and search/filter route; retain all provider options/API key handling.
- [ ] Render catalog pills and actual asset detail + compatible versions/dependencies/installation review/error/progress flows.
- [ ] Use DownloadTaskManager as sole task model, one top-right Download Center action; compact history pills and active controls. Test cancel/retry/paused/progress/completed/error without sending live requests.
- [ ] Screenshot both orientations and compact phone; no second column of completed tasks, no duplicate entry.

## 5. Instances and resources
Files: Natives/Drift/DriftInstancesViewController.m, DriftProfileViewController.m, DriftResourceViewController.m; preserve PLProfiles, ModpackImportService, ModpackExportService, WorldService, ServerService, game directories, existing component installer.
- [ ] Test search/current/viewed/Play/save selection, no duplicate creation, isolated directory and error paths. Preserve existing settings and correct game folder.
- [ ] Rebuild creation/detail/storage/migrate/resource/world/server/file/component screens and sheet controls; avoid destructive actions in screenshot tests.
- [ ] Cover all mapped routes and compare screenshots including empty and long names; verify in-place update data and instance identity.

## 6. Accounts, settings, AI and secondary routes
Files: Natives/Drift/DriftAccountsViewController.m, DriftSettingsViewController.m, DriftAIViewController.m, DriftSecondaryViewController.m; real auth classes, AvatarManager, PLPreferences/LauncherPreferences metadata, AiSessionStore/AiProviderStore/AiAgent, BackgroundManager and news/update services.
- [ ] Account actions and avatar; Microsoft system authentication retained. Login success returns to correct route, never invent active identity.
- [ ] Settings categories/search and every actual preference control: use actual preference keys, types and validation rather than prototype sample values; shared rows/tile layout, preserve localization + theme and background.
- [ ] AI actual saved sessions, new chat, model/provider/safety/edit settings; no mock responses. Rebuild launcher tools, news/announcements, JIT status, about/update, errors/log access. Render consistent compact headers and native sheets; preserve allowed system panels.
- [ ] Screenshot every reachable top-level page, expandable section and sheet; action tests validate routing into actual services, not simply source-string checks.

## 7. Native verification + release
- [ ] Check route coverage manifest against live new router; no visible legacy controller instantiation on any launcher route. Only documented system or in-game exceptions.
- [ ] Run complete portable preflight plus Xcode native verification. Verify simulator runner availability (macos-26-intel Xcode 26+) and screenshot real production hierarchy through actual UIWindow; never substitute HTML for native screenshot. If simulator can't run, report blocker and do not call visual parity verified.
- [ ] Compare reference vs native screenshots in matched device geometry/sample state; preview all five tabs in portrait and both landscape orientations, short devices, light/dark, no clipping, long names, selection and safe-area tests. Native material pixel-level variation expected; geometry/content structure must match.
- [ ] Preserve bundle ID and original runtime/data paths; test launch coordinator, real download/setting flows with safe fixtures; explicitly list unavailable phone-only JIT/signing/launch proof.
- [ ] Only after gates pass, merge without overwriting unrelated commits and start regular IPA compile. Keep status separate: native screenshots, compilation, device QA. Deliver verified artifact only then.
