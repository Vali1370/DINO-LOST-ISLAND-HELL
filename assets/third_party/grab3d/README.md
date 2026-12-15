# Grab3D asset evaluation

The CI pipeline downloads a curated set of CC0 GLB models from [Grab3D](https://grab3d.com/models/) into this folder during import and smoke testing.

## Selected assets

- Dinosaurs: Spinosaurus, Brachiosaurus, Stegosaurus, Triceratops, Velociraptor, Realistic T-Rex, T-Rex and Low Poly T-Rex.
- Environment: Jungle Tree, Fern and Rainforest.
- The downloader prefers the **Light** GLB variant when the catalog offers one.
- Exact URLs, variants, triangle/vertex counts, dimensions, rig state and animation clips are written to `asset-register.json` in the CI workspace.

## Gameplay compatibility

The selected dinosaur models currently have **no rig and no animation clips**. Godot can import and render them, but they are not drop-in replacements for the moving enemies. Replacing the current animated enemy GLBs with these static meshes would make enemies slide/rotate as rigid statues and remove walk/run/roar animation. The CI smoke test therefore verifies their GLB import and renderable geometry without promoting them into the live enemy roster.

The low-poly T-Rex (about 4k triangles) may be evaluated later as a distant LOD. High-detail dinosaurs are better suited to static set pieces, turntable/cinematic shots or after proper skeletal rigging and animation have been authored and tested.

All models are listed as **CC0-1.0** in Grab3D's per-model metadata. See https://grab3d.com/developers/ and the model-specific license field.
