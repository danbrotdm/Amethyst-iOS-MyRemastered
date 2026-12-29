# Approved Drift native polish implementation plan

**Goal:** Translate the reviewed Air-Polished-Adaptive-UI design into the existing native launcher, retaining actual account, profile, download, AI, JIT and settings services.

**Architecture:** Keep the isolated native branch and UIKit navigation/route architecture. Use a shared visual policy and native UIKit materials, not a WebView. Preserve existing safe areas, app identity, settings and save data.

- [ ] Add portable regression coverage for camera-side padding, balanced Home sizing, scroll edges and wallpaper contrast.
- [ ] Update the Home composition, navigation glyphs and selected state, shared materials and scroll treatment. Keep actionable hit targets 44pt or larger and light/dark support.
- [ ] Update settings card icon wells, text alignment, AI/accounts compact toolbar, instance preview and profile artwork persistence using the existing atomic profile store. Preserve original routes and functionality.
- [ ] Store the exact approved review as a design reference; regenerate and hash the native glyphs.
- [ ] Run full portable preflight and native visual gate on the exact committed source. Inspect actual screenshots. Only then issue the isolated package handoff and verify the actual IPA.

Scope: iOS 14+, iOS 26 native UIGlassEffect when available, preserve selected profile, app identity, save files, and user backgrounds; no production-branch merge, no API key embedded, no replacement of real provider or game functions. Real-device smoke testing remains separate.
