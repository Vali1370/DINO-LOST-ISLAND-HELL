# DINO: LOST ISLAND HELL

A third-person dinosaur survival-action campaign built with Godot 4.3 for Android.

## Campaign

The game contains six connected chapters:

1. The Forbidden Jungle
2. Herbivore Valley
3. The Abandoned Lab
4. The Black Marsh
5. The Hunting Grounds
6. Heart of the Island

## Gameplay

- Third-person player character with mobile movement, camera, combat and touch controls.
- Four weapons: Assault Rifle, Shotgun, SMG and Bazooka.
- Dinosaur encounters with imported 3D models and animation.
- Mission-specific objectives and collectible story items.
- Procedural jungle, terrain, shore rocks and animated surrounding ocean.
- A ranger radio relay cabin in Chapter 01.
- A walk-in research facility and a ladder-access underground laboratory in Chapter 03.
- Falling into the surrounding ocean is lethal. Player death opens a restart screen that returns the campaign to Chapter 01.
- Six chapter scenes and all existing dinosaur/environment assets are retained.

## Android build

The repository includes an Android export preset and a GitHub Actions workflow. A successful workflow publishes a debug-signed APK for ARM32 and ARM64 Android devices. It is a test build, not a Play Store release.

Every push to `main` starts the Android build workflow. Download the APK from the successful workflow's GitHub Release.

## Verification notes

The automated smoke tests run in GitHub Actions on Linux. A successful CI run verifies project import, gameplay smoke tests and Android export, but does not replace testing on a physical Android phone. Real-device performance and touch-control checks should still be performed on the target device.

## Open the project

1. Install Godot 4.3 or a compatible Godot 4 release.
2. Clone or download this repository.
3. Open `project.godot` in Godot.
4. Run the project from the editor, or install the APK from the latest successful Android workflow.
