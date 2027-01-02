# Air gameplay V4 implementation plan
> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax.
**Goal:** Adaptive viewport and lightweight, customizable HUD using Air's existing input engine.
**Architecture:** A portable viewport geometry helper shared by UIKit adapters, then a native menu/rail and built-in control maps, with copy-safe editing through existing profile/settings persistence.
**Tech stack:** Objective-C/UIKit, C geometry checks, existing GLFW/SDL and Metal renderer, JSON control maps.
**Spec:** docs/superpowers/specs/2027-01-02-air-gameplay-v4-design.md

## Phase 1: viewport correctness
- [ ] Write/run a C regression test for both cutout sides, square devices, unknown/unequal safe insets, external/mode fullscreen, and local input coordinates.
- [ ] Implement geometry helper and UIKit camera-side identification based on existing Drift coordinate conversion.
- [ ] Integrate actual touch/surface bounds, coordinate paths, pointer position, control safe-area intersection; preserve external display and renderer callbacks. Mode is latched at launch, no forced restart.
- [ ] Verify portable preflight and source integration.
## Phase 2: rail and quick menu
- [ ] Test action IDs, keyboard-focus/touch passthrough and camera-side rail frame invariants.
- [ ] Update GameMenuOverlayView with Air icon and optional rail actions; respect FPS visibility and persistent user flags, hide touch utilities on controller.
- [ ] Reuse existing ten actions in compact grouped native panel with game window selector. Retain confirmation and no viewport changes until restart.
## Phase 3: presets and controls editor
- [ ] Test five non-destructive layout templates, keys/geometry, JSON import validation and copy semantics.
- [ ] Implement compatible preset resources/selection and real glyphs, preserving legacy default and user maps; profile selection and mirrored layouts.
- [ ] Improve canvas-first editor and contextual inspector, add controls/joystick/drawers, maintain undo/redo and save copy/test behavior, controls mapping UI.
- [ ] Render native fixture states in both orientations and compact phone; verify engine integration and current UI visual regressions. Compile full regular sideload IPA only after required gate.
