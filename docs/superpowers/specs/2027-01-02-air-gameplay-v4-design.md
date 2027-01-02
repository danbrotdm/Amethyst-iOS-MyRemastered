# Air gameplay V4 / controls V3
Design reference: gameplay V4 (camera-side grouped utility rail, lightweight thumb controls, grouped side quick actions; adaptive and immersive window modes) and controls V3 (single large preset preview, personal layouts and controller profiles, canvas-first layout editor). These previews are concept renders, not screenshots of a running game.

## Requirements
- Fit the actual game surface to a device-informed adaptive viewport; use the existing renderer size callbacks and coordinate mapping. Use only the known cutout-side inset when the other inset is merely mirrored, never guess a device's camera geometry. Square screens and external displays remain fullscreen. Immersive option remains available; changing mode takes effect at next game start if hot-resizing cannot be proved safe.
- Keep Minecraft's vanilla crosshair, hotbar, menus, and world rendering intact. Do not introduce per-frame blur/effects. Preserve existing control layouts, keybindings, saves, profiles, JIT and other game functionality.
- On adaptive notched phones, make existing Air control access and chat, inventory, pause visible in the otherwise unused camera-side safe strip. Keep transparent touch gameplay controls and larger actual target sizes. Controller-only option and auto-hide/restore on disconnect. Do not let overlay capture game touches or keyboard/controller input.
- Preserve all existing quick-menu operations and add a native game-window mode selector. Force close remains explicitly confirmed.
- Provide protected Minimal, Classic, Combat, Builder, Controller-only layouts, existing JSON compatibility, explicit user copies, separate My layouts and Controller mapping, default/profile selection, drag/resize, opacity, shape, binding, game/menu visibility, test and undo/redo. No macros or automatic in-game actions. Existing layouts are not overwritten.
- Actual UIKit previews must validate visual geometry; distinguish portable math tests, simulator component previews, and physical gameplay (not verified on cloud).
- Isolate feature on feature/drift-gameplay-v4 based on 142143f. Do not touch launcher packaging on feature/drift-native-rebuild or production feature/air-design.

## Approach
Reuse existing SurfaceViewController, GameMenuOverlayView, ControlLayout/ControlButton/ControlJoystick/ControlDrawer, PLPreferences/PLProfiles, and Drift native settings components. Avoid new engine or game modifications. A small shared pure geometry helper pins aspect/safe area and touch-coordinate invariants. Native test fixture can use a disposable demo background; it must not be described as live Minecraft. 
