# Grab3D asset evaluation

The CI pipeline uses Grab3D's documented, keyless JSON catalogue API:

- Catalogue: https://grab3d.com/api/v1/models.json
- Developer/API documentation: https://grab3d.com/developers/
- Download URL format: https://grab3d.com/dl/<slug>/<file>

## Selected static dinosaurs

The downloader fetches these verified catalogue slugs, preferring the **Light** GLB variant:

- Spinosaurus
- Brachiosaurus
- Stegosaurus
- Triceratops
- Velociraptor
- Realistic T-Rex
- T-Rex
- Low Poly T-Rex

The downloader also scans the live catalogue for additional dinosaur-tagged models with a non-null `rigged` record and downloads up to eight rigged candidates into `rigged_candidates/`. Every selected model must report CC0-1.0. Exact source URLs, variants, dimensions, topology, skins and animation clips are recorded in `asset-register.json`.

## Gameplay compatibility

The eight named Grab3D showcase dinosaurs are static poses without skeletons or animation clips. They are **not** substituted for moving enemies. Doing so would remove the existing Idle/Walk/Run/Roar animation and produce sliding statues. Godot smoke tests import each static GLB to verify that its materials and renderable geometry are usable.

A discovered rigged dinosaur candidate is not automatically promoted into the live roster. It must first pass GLB skin/animation checks, then Godot import and in-scene animation playback tests. Only a compatible model for a matching species can replace an existing enemy.

## Mobile considerations

The full versions contain 4K textures and hundreds of thousands of triangles. The downloader prefers each model's 1K Light variant. Even these are treated as showcase/reference assets until a mobile performance test justifies using them in active encounters.

## License and provenance

Grab3D marks the selected catalogue entries CC0-1.0. Each downloaded package includes its own `LICENSE.txt` and `manifest.json`; the catalogue record is retained in the generated asset register.
