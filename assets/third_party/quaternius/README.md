# Quaternius Animated Dinosaur Assets

Six animated dinosaur GLBs are downloaded at CI time from a pinned snapshot of
the Quaternius dinosaur pack mirror. The upstream Quaternius pack page identifies
the original pack as CC0-1.0 and lists six animated dinosaurs.

- Original pack: https://quaternius.com/packs/animateddinosaurs.html
- Original asset listing: https://quaternius.itch.io/animated-lowpoly-dinosaurs
- Source mirror: https://github.com/trebeljahr/quaternius-showcase
- Pinned source commit: e47a86cdc6a7c57ea8c8e515602953da2e24c50e
- License: CC0-1.0 (the mirror's LICENSES.md maps dinosaurs_pack to the original Quaternius CC0 pack)

Models: Apatosaurus, Parasaurolophus, Stegosaurus, T-Rex, Triceratops and
Velociraptor. The CI downloader verifies GLB v2, mesh geometry, at least one
skin and embedded animation clips before Godot import. Godot smoke tests then
verify that Skeleton3D and AnimationPlayer nodes are importable.

These are stylized low-poly assets, not realistic high-detail replacements. The mirror is used only as a pinned transport source; the pack attribution and license remain with Quaternius.
They are candidate assets only: no campaign enemy path is changed until
in-engine scale, animation playback and live encounter tests pass.
