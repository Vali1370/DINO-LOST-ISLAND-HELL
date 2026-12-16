# Weapon model credits and licenses

All four models below are sourced from the pinned revision of
[Touhid-HZ/shooter-asset-library](https://github.com/Touhid-HZ/shooter-asset-library).
Its [ATTRIBUTION.md](https://github.com/Touhid-HZ/shooter-asset-library/blob/main/ATTRIBUTION.md)
states that the redistributed Kenney and Quaternius models are CC0 1.0.

| In-game weapon | Imported model | Original pack |
|---|---|---|
| Assault Rifle | q-guns50-assaultrifle-2.glb | Quaternius 50 Low-Poly Guns |
| Shotgun | q-guns50-shotgun-2.glb | Quaternius 50 Low-Poly Guns |
| SMG | q-guns50-submachinegun-2.glb | Quaternius 50 Low-Poly Guns |
| Bazooka | k-weapon-rocketlauncher.glb | Kenney Weapon |

The game downloads these pinned GLB files during CI before Godot import.
They are included in the exported game as local assets; runtime internet access
is not required. The procedural meshes remain as a fallback if an asset is absent.
