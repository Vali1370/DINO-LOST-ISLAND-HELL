# CRIMSON BIOFIEND — asset integration

The supplied Meshy GLB is the intended visual for the CRIMSON enemy.

## Required local asset placement

Copy the supplied file into this exact project path and rename it:

`assets/monsters/crimson_biofiend.glb`

The source file is 77,800,376 bytes (about 74.2 MiB) and contains one mesh (1,258,404 vertices / 2,156,012 triangles), one PBR material and three 2K textures (base color, metallic/roughness and normal). The measured source bounds are approximately 1.36 × 1.90 × 1.19 model units. The current scene scale of 2.35 gives an approximate rendered height of 4.46 units, close to the 4.6-unit gameplay capsule. It has **no skeleton/skin and no animation tracks**. Godot can render it as a static mesh, but it is not animation-ready.

## Mobile optimization gate

Before shipping on Android, make an optimized mobile copy:
- target roughly 30k–80k triangles for the first mobile LOD;
- retain a higher-detail source only for close-up authoring;
- bake or preserve normal/roughness/color detail in texture maps;
- create at least two LOD levels and verify silhouette at gameplay distance;
- use a collision capsule independent of the render mesh.

Do not overwrite the original GLB. The game currently uses the source unchanged when present; its current 2.35 scene scale is only a provisional fit based on the measured source bounds. Until the optimized asset is committed and visually checked in Godot, treat it as an integration preview, not a mobile-ready final.

## Rig and animation

The supplied GLB is static. For articulated stalking, attack and death animation, rig the mesh in Blender or an equivalent DCC tool, then export a separate animated GLB. Until that is supplied, the AI uses whole-body procedural poses. These include a crouched stalking pose, a compressed telegraph before attacks, a forward-leaning pounce, and a recovery pose. These are not limb-articulated animation clips.

## Fiction

CRIMSON BIOTECH INDUSTRIES privately funded a classified hybrid-genetics program combining traits from multiple animal species. CRIMSON is a huge escaped prototype. It shadows the player, tracks movement noise, searches the last known location after losing sight, and attacks at close range.
