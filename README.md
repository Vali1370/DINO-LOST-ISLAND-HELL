# DINO: LOST ISLAND

A 3D first-person survival horror prototype for Android, built with Godot 4.

## Current prototype

- First-person player controller with mouse look and touch-drag camera look.
- Basic player health and damage handling.
- First Velociraptor enemy prototype with detection, pursuit, and close-range attacks.
- CRIMSON Biofiend: a huge hybrid-genetics prototype that stalks the player, detects line of sight and sprint noise, searches the last known position, telegraphs a pounce, lunges at close range, and recovers before striking again.
- CRIMSON encounter HUD: its identity and boss health bar remain hidden until the creature detects the player or takes damage.
- Virtual mobile joystick with RUN, JUMP, FIRE, and RELOAD buttons.
- First-person sidearm placeholder with raycast shooting, limited magazine/reserve ammo, and timed reload.
- Procedurally generated low-poly forest with trees and scattered rocks.
- Atmospheric environment with ambient lighting and distance fog.
- On-screen survival HUD with health bar, ammunition counter, and crosshair.
- Damage flash feedback and a game-over screen when player health reaches zero.
- A simple test arena in Level 01.

## CRIMSON Biofiend asset

The supplied Meshy GLB should be copied to `assets/monsters/crimson_biofiend.glb`. See [assets/monsters/README.md](assets/monsters/README.md) for its measured geometry, rigging limitations and Android optimization requirements. If the GLB is absent, the enemy scene creates a procedural placeholder so the project can still load.

## Controls

### Desktop
- **WASD** — Move
- **Shift** — Run
- **Space** — Jump
- **Mouse** — Look around
- **Left mouse button** — Capture mouse
- **Left mouse button** — Fire (after mouse capture)
- **F** — Fire
- **R** — Reload
- **Escape** — Release mouse

### Mobile
- **Left virtual joystick** — Move
- **Drag on the right side** — Look around
- **RUN** — Sprint
- **JUMP** — Jump
- **FIRE** — Shoot
- **RELOAD** — Reload

## Open the project

1. Install Godot 4.3 or a compatible Godot 4 release.
2. Clone or download this repository.
3. Copy the supplied model to `assets/monsters/crimson_biofiend.glb` (see asset notes).
4. Open the `project.godot` file in Godot.
5. Run the project (F6/F5).

## Roadmap

- [x] Initial Godot project structure
- [x] First-person player prototype
- [x] Player health and damage
- [x] Basic Velociraptor enemy AI
- [x] CRIMSON stalker AI, telegraphed pounce attack and Level 01 encounter scene
- [x] CRIMSON boss health HUD and encounter smoke-test coverage
- [x] Virtual mobile joystick and action buttons
- [x] Procedural forest environment, fog, and atmosphere
- [x] Basic sidearm shooting and ammunition/reload system
- [x] Dinosaur damage response via hitscan ray
- [x] Android export preset and automated GitHub Actions APK build pipeline
- [ ] Import and optimize the supplied CRIMSON GLB for mobile
- [ ] Rig CRIMSON and author stalk / attack / hit / death animations
- [ ] Android device testing

## Android APK build

Every push to `main` starts the Android APK workflow. When the workflow succeeds, download the `DINO-LOST-ISLAND-Android-APK` artifact from the repository Actions run. The APK is a debug-signed test build for arm64 Android devices, not a Play Store release.

This remains an early prototype. The CRIMSON GLB is not included in the repository yet, and the current source model is not mobile-optimized or animation-rigged. Mobile controls and gameplay still need testing on a real device.