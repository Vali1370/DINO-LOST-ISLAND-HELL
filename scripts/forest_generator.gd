extends Node3D

@export_range(30, 260, 1) var tree_count: int = 92
@export var area_radius: float = 58.0
@export var minimum_spacing: float = 3.0
@export_range(20, 220, 1) var undergrowth_count: int = 52

var _rng := RandomNumberGenerator.new()
var _tree_positions: Array[Vector2] = []
var _asset_cache: Dictionary = {}
var _landscape_instance_counts: Dictionary = {}
var _imported_tree_paths := [
    "res://assets/third_party/trees/trees/fan-palm.glb",
    "res://assets/third_party/trees/trees/oak-tree.glb",
    "res://assets/third_party/trees/trees/pine-tree.glb",
    "res://assets/third_party/trees/trees/weeping-willow.glb",
    "res://assets/third_party/trees/trees/dead-tree.glb",
    "res://assets/third_party/trees/trees/acacia-tree.glb",
    "res://assets/third_party/trees/trees/birch-tree.glb",
    "res://assets/third_party/trees/trees/italian-cypress.glb",
    "res://assets/third_party/jungle/jungle/coconut-palm.glb",
    "res://assets/third_party/jungle/jungle/banana-plant.glb"
]
var _imported_understory_paths := [
    "res://assets/third_party/trees/trees/fern.glb",
    "res://assets/third_party/trees/trees/flowering-shrub.glb",
    "res://assets/third_party/trees/trees/round-bush.glb",
    "res://assets/third_party/jungle/jungle/monstera.glb",
    "res://assets/third_party/jungle/jungle/bamboo-clump.glb",
    "res://assets/third_party/jungle/jungle/mossy-boulders.glb",
    "res://assets/third_party/jungle/jungle/fallen-log.glb",
    "res://assets/third_party/polyhaven/rock_face_01/rock_face_01.gltf",
    "res://assets/third_party/trees/trees/grass-tuft.glb",
    "res://assets/third_party/trees/trees/mushroom-cluster.glb",
    "res://assets/third_party/trees/trees/wildflower-patch.glb"
]

func _ready() -> void:
    add_to_group("forest_generator")
    var stage_index := 1
    var stage_value: Variant = get_parent().get("stage_number") if get_parent() != null else null
    if stage_value != null:
        stage_index = clampi(int(stage_value), 1, 6)
    # Each sector gets a deterministic but different vegetation layout and density.
    _rng.seed = 2004 + stage_index * 7919
    tree_count = clampi(148 - stage_index * 4, 124, 148)
    undergrowth_count = clampi(62 - stage_index * 2, 50, 62)
    area_radius = 154.0 + float(stage_index) * 6.0
    minimum_spacing = 3.35 + float(stage_index) * 0.14
    match stage_index:
        1:
            _imported_tree_paths = [
                "res://assets/third_party/jungle/jungle/coconut-palm.glb",
                "res://assets/third_party/jungle/jungle/banana-plant.glb",
                "res://assets/third_party/trees/trees/fan-palm.glb",
                "res://assets/third_party/trees/trees/oak-tree.glb",
                "res://assets/third_party/trees/trees/acacia-tree.glb"
            ]
        2:
            _imported_tree_paths = [
                "res://assets/third_party/trees/trees/acacia-tree.glb",
                "res://assets/third_party/trees/trees/birch-tree.glb",
                "res://assets/third_party/trees/trees/pine-tree.glb",
                "res://assets/third_party/trees/trees/oak-tree.glb"
            ]
        3:
            _imported_tree_paths = [
                "res://assets/third_party/trees/trees/dead-tree.glb",
                "res://assets/third_party/trees/trees/weeping-willow.glb",
                "res://assets/third_party/trees/trees/italian-cypress.glb"
            ]
        4:
            _imported_tree_paths = [
                "res://assets/third_party/trees/trees/weeping-willow.glb",
                "res://assets/third_party/trees/trees/dead-tree.glb",
                "res://assets/third_party/jungle/jungle/coconut-palm.glb"
            ]
        5:
            _imported_tree_paths = [
                "res://assets/third_party/trees/trees/acacia-tree.glb",
                "res://assets/third_party/trees/trees/birch-tree.glb",
                "res://assets/third_party/trees/trees/pine-tree.glb",
                "res://assets/third_party/trees/trees/dead-tree.glb"
            ]
        6:
            _imported_tree_paths = [
                "res://assets/third_party/trees/trees/dead-tree.glb",
                "res://assets/third_party/trees/trees/pine-tree.glb",
                "res://assets/third_party/trees/trees/italian-cypress.glb"
            ]
    var quality_factor := 1.0
    if is_instance_valid(GameSettings):
        quality_factor = [0.55, 0.8, 1.0][GameSettings.graphics_quality]
    tree_count = maxi(30, int(float(tree_count) * quality_factor))
    undergrowth_count = maxi(20, int(float(undergrowth_count) * quality_factor))
    _apply_ground_pbr()
    _create_surrounding_ocean()
    _create_forest()
    _create_mountain_range()

func _create_mountain_range() -> void:
    var stage_index := 1
    var stage_value: Variant = get_parent().get("stage_number") if get_parent() != null else null
    if stage_value != null:
        stage_index = clampi(int(stage_value), 1, 6)
    var stage_scales := [3.75, 3.83, 3.79, 3.93, 3.89, 3.99]
    var extent: float = 60.0 * stage_scales[stage_index - 1]
    var cliff_path := "res://assets/environment/rocks/cliff_wall.glb"
    var cliff_scale := 4.0
    var segment_width := 6.0 * cliff_scale
    var segment_count := maxi(10, ceili(extent * 1.58 / segment_width))
    var first_center := -float(segment_count - 1) * segment_width * 0.5
    var cliff_collision := Vector3(6.0, 3.43, 1.91) * cliff_scale

    # Four broken, irregular cliff ridges make the expanded landmass read as
    # a real island instead of a square test plane. Modules tile edge-to-edge.
    for index in range(segment_count):
        # Keep two wide beach corridors per shoreline so the ocean remains
        # reachable; the rest of the coast is protected by tall natural cliffs.
        if index == segment_count / 2 - 1 or index == segment_count / 2:
            continue
        var along := first_center + float(index) * segment_width
        _spawn_landscape_model(cliff_path, Vector3(along, 0.0, -extent * 0.79), cliff_scale, PI + _rng.randf_range(-0.025, 0.025), cliff_collision)
        _spawn_landscape_model(cliff_path, Vector3(along, 0.0, extent * 0.79), cliff_scale, _rng.randf_range(-0.025, 0.025), cliff_collision)
        _spawn_landscape_model(cliff_path, Vector3(-extent * 0.79, 0.0, along), cliff_scale, PI * 0.5 + _rng.randf_range(-0.025, 0.025), Vector3(cliff_collision.z, cliff_collision.y, cliff_collision.x))
        _spawn_landscape_model(cliff_path, Vector3(extent * 0.79, 0.0, along), cliff_scale, -PI * 0.5 + _rng.randf_range(-0.025, 0.025), Vector3(cliff_collision.z, cliff_collision.y, cliff_collision.x))

    var stack_path := "res://assets/environment/rocks/sea_stack.glb"
    _spawn_landscape_model(stack_path, Vector3(extent * 0.82, 0.0, -extent * 0.73), 1.55, 0.1, Vector3(7.0, 7.8, 7.0) * 1.55)
    _spawn_landscape_model(stack_path, Vector3(extent * 0.82, 0.0, extent * 0.66), 1.35, 1.0, Vector3(7.0, 7.8, 7.0) * 1.35)
    _spawn_landscape_model("res://assets/environment/rocks/rock_arch.glb", Vector3(-extent * 0.66, 0.0, extent * 0.67), 1.55, -0.4, Vector3(7.0, 3.4, 4.0) * 1.55)

    # Large inland mesas create a mountainous skyline beyond the forest canopy.
    var mesa_path := "res://assets/environment/rocks/desert_mesa.glb"
    var mountain_sites := [
        Vector3(extent * 0.48, 0.0, -extent * 0.44),
        Vector3(-extent * 0.48, 0.0, -extent * 0.42),
        Vector3(-extent * 0.45, 0.0, extent * 0.44),
        Vector3(extent * 0.38, 0.0, extent * 0.48)
    ]
    for mountain_index in range(mountain_sites.size()):
        var mountain_scale := 1.55 + float(mountain_index % 2) * 0.22
        _spawn_landscape_model(mesa_path, mountain_sites[mountain_index], mountain_scale,
            _rng.randf_range(-0.28, 0.28), Vector3(18.0, 5.7, 17.0) * mountain_scale)

    # Small grass-topped islets provide a natural horizon around the main landmass.
    var islet_path := "res://assets/environment/rocks/small_island.glb"
    _spawn_landscape_model(islet_path, Vector3(extent + 10.0, -0.15, -extent * 0.34), 1.35, 0.55, Vector3(12.0, 3.0, 12.0) * 1.35)
    _spawn_landscape_model(islet_path, Vector3(-extent - 10.0, -0.18, extent * 0.30), 1.15, -0.7, Vector3(12.0, 3.0, 12.0) * 1.15)
    _spawn_landscape_model(islet_path, Vector3(extent * 0.28, -0.12, -extent - 11.0), 0.92, 0.9, Vector3(12.0, 3.0, 12.0) * 0.92)

    # Real-scale, textured granite boulders break up the flat interior terrain.
    var boulder_path := "res://assets/environment/rocks/granite_boulder.glb"
    var boulder_set_path := "res://assets/environment/rocks/boulder_set.glb"
    var rock_pile_path := "res://assets/environment/rocks/rock_pile.glb"
    for index in range(42):
        var point := Vector2(_rng.randf_range(-extent * 0.62, extent * 0.62), _rng.randf_range(-extent * 0.62, extent * 0.62))
        if point.length() < 30.0 or _is_landmark_clear_zone(point):
            continue
        var size := _rng.randf_range(0.75, 1.75)
        var source_path := boulder_path if index % 3 == 0 else (boulder_set_path if index % 3 == 1 else rock_pile_path)
        var collision_extent := Vector3(3.4, 1.4, 3.2) * size
        _spawn_landscape_model(source_path, Vector3(point.x, 0.0, point.y), size, _rng.randf_range(0.0, TAU), collision_extent)


func _spawn_landscape_model(resource_path: String, origin: Vector3, uniform_scale: float, yaw: float, collision_size: Vector3 = Vector3.ZERO) -> bool:
    var packed_scene := _asset_cache.get(resource_path) as PackedScene
    if packed_scene == null:
        if not ResourceLoader.exists(resource_path):
            push_warning("Landscape GLB is missing: " + resource_path)
            return false
        var loaded_resource = load(resource_path)
        if not loaded_resource is PackedScene:
            push_warning("Landscape model could not be imported: " + resource_path)
            return false
        packed_scene = loaded_resource as PackedScene
        _asset_cache[resource_path] = packed_scene

    var instance := packed_scene.instantiate()
    if not instance is Node3D:
        instance.queue_free()
        return false
    var model := instance as Node3D
    var asset_base_name := resource_path.get_file().get_basename().to_pascal_case()
    var instance_number := int(_landscape_instance_counts.get(resource_path, 0))
    _landscape_instance_counts[resource_path] = instance_number + 1
    model.name = "%s_%03d" % [asset_base_name, instance_number]
    var mesh_nodes := model.find_children("*", "MeshInstance3D", true, false)
    var valid_meshes := 0
    for node in mesh_nodes:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            mesh_instance.free()
            continue
        valid_meshes += 1
        var mesh_name := mesh_instance.name.to_lower()
        if mesh_name.contains("water") or mesh_name == "sea" or mesh_name.begins_with("sea_") or mesh_name.contains("ocean"):
            mesh_instance.visible = false
    if valid_meshes == 0:
        model.free()
        push_warning("Landscape GLB has no renderable mesh: " + resource_path)
        return false
    model.position = origin
    model.scale = Vector3.ONE * uniform_scale
    model.rotation.y = yaw
    add_child(model)

    if collision_size.length() > 0.01:
        var body := StaticBody3D.new()
        body.name = "LandscapeRockCollider"
        body.position = origin + Vector3(0.0, collision_size.y * 0.5, 0.0)
        body.rotation.y = yaw
        var shape_node := CollisionShape3D.new()
        var box := BoxShape3D.new()
        box.size = collision_size
        shape_node.shape = box
        body.add_child(shape_node)
        add_child(body)
    return true


func _apply_ground_pbr() -> void:
    var ground_mesh := get_parent().get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
    if not is_instance_valid(ground_mesh):
        return
    var ground_material := _load_pbr_material("res://assets/materials/ground/ground", 12.0)
    if ground_material != null:
        ground_mesh.material_override = ground_material

func _load_pbr_material(base_path: String, tile_scale: float) -> StandardMaterial3D:
    var albedo := load(base_path + "_albedo.jpg") as Texture2D
    if albedo == null:
        return null
    var material := StandardMaterial3D.new()
    material.albedo_texture = albedo
    material.roughness = 1.0
    material.uv1_scale = Vector3(tile_scale, tile_scale, 1.0)
    var normal_map := load(base_path + "_normal.jpg") as Texture2D
    if normal_map != null:
        material.normal_enabled = true
        material.normal_texture = normal_map
        material.normal_scale = 0.72
    var roughness_map := load(base_path + "_roughness.jpg") as Texture2D
    if roughness_map != null:
        material.roughness_texture = roughness_map
    return material

func _create_forest() -> void:
    var bark := _material(Color(0.075, 0.043, 0.026), 1.0)
    var bark_light := _material(Color(0.16, 0.095, 0.052), 1.0)
    var bark_pbr := _load_pbr_material("res://assets/materials/bark/bark", 1.35)
    if bark_pbr != null:
        bark = bark_pbr
        bark_light = bark_pbr
    var leaf_dark := _material(Color(0.012, 0.043, 0.025), 1.0)
    var leaf_mid := _material(Color(0.022, 0.095, 0.043), 1.0)
    var leaf_light := _material(Color(0.055, 0.15, 0.064), 1.0)
    var moss := _material(Color(0.045, 0.105, 0.045), 1.0)
    var rock_mat: Material = _load_pbr_material("res://assets/materials/rock/rock", 1.8)
    if rock_mat == null:
        rock_mat = _material(Color(0.075, 0.09, 0.078), 1.0)
    var bush_mat := _material(Color(0.018, 0.07, 0.032), 1.0)
    var fern_mat := _material(Color(0.035, 0.13, 0.052), 0.95)
    var leaf_pbr := _load_pbr_material("res://assets/materials/leaves/leaves", 1.0)
    if leaf_pbr != null:
        fern_mat = leaf_pbr
    var dead_leaf := _material(Color(0.13, 0.105, 0.055), 1.0)

    for index in range(tree_count):
        var point := _find_tree_position()
        if point == Vector2.ZERO:
            continue
        _tree_positions.append(point)
        var canopy: Material = leaf_dark if index % 4 == 0 else (leaf_light if index % 3 == 0 else leaf_mid)
        var tree_origin := Vector3(point.x, 0.0, point.y)
        if index < 42 and _spawn_imported_model(_imported_tree_paths[index % _imported_tree_paths.size()], tree_origin, 0.78, 1.28):
            continue
        _make_tree(tree_origin, bark if index % 3 else bark_light, canopy, index)

    for index in range(undergrowth_count):
        var point := Vector2(_rng.randf_range(-area_radius, area_radius), _rng.randf_range(-area_radius, area_radius))
        if absf(point.x) < 4.5 and point.y > -22.0 and point.y < 14.0:
            continue
        if _is_landmark_clear_zone(point):
            continue
        var understory_origin := Vector3(point.x, 0.0, point.y)
        if index < 24 and _spawn_imported_model(_imported_understory_paths[index % _imported_understory_paths.size()], understory_origin, 0.65, 1.15):
            continue
        _make_fern(understory_origin, fern_mat)

    for index in range(30):
        var bush := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radius = _rng.randf_range(0.35, 0.85)
        mesh.height = mesh.radius * 1.25
        bush.mesh = mesh
        bush.material_override = bush_mat
        var bush_point := Vector2(_rng.randf_range(-area_radius, area_radius), _rng.randf_range(-area_radius, area_radius))
        if _is_landmark_clear_zone(bush_point):
            bush.free()
            continue
        bush.position = Vector3(bush_point.x, mesh.radius * 0.36, bush_point.y)
        bush.scale = Vector3(_rng.randf_range(0.8, 1.6), _rng.randf_range(0.45, 0.8), _rng.randf_range(0.8, 1.5))
        add_child(bush)

    for index in range(18):
        var rock := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radius = _rng.randf_range(0.3, 1.0)
        mesh.height = mesh.radius * _rng.randf_range(0.7, 1.25)
        rock.mesh = mesh
        rock.material_override = rock_mat
        var rock_point := Vector2(_rng.randf_range(-area_radius, area_radius), _rng.randf_range(-area_radius, area_radius))
        if _is_landmark_clear_zone(rock_point):
            rock.free()
            continue
        rock.position = Vector3(rock_point.x, mesh.radius * 0.28, rock_point.y)
        rock.scale = Vector3(_rng.randf_range(0.8, 1.7), _rng.randf_range(0.35, 0.7), _rng.randf_range(0.8, 1.5))
        add_child(rock)
        var rock_body := StaticBody3D.new()
        rock_body.name = "RockCollider"
        rock_body.position = rock.position
        rock_body.rotation = rock.rotation
        var rock_collision := CollisionShape3D.new()
        var rock_shape := BoxShape3D.new()
        rock_shape.size = Vector3(mesh.radius * 1.75 * rock.scale.x, mesh.radius * 1.45 * rock.scale.y, mesh.radius * 1.75 * rock.scale.z)
        rock_collision.shape = rock_shape
        rock_body.add_child(rock_collision)
        add_child(rock_body)

    for index in range(36):
        var litter := MeshInstance3D.new()
        var leaf_mesh := SphereMesh.new()
        leaf_mesh.radius = _rng.randf_range(0.08, 0.22)
        leaf_mesh.height = 0.035
        litter.mesh = leaf_mesh
        litter.material_override = dead_leaf if index % 3 else moss
        var litter_point := Vector2(_rng.randf_range(-area_radius, area_radius), _rng.randf_range(-area_radius, area_radius))
        if _is_landmark_clear_zone(litter_point):
            litter.free()
            continue
        litter.position = Vector3(litter_point.x, 0.025, litter_point.y)
        litter.rotation.y = _rng.randf_range(0.0, TAU)
        litter.scale = Vector3(_rng.randf_range(1.0, 2.5), 1.0, _rng.randf_range(0.6, 1.4))
        add_child(litter)

    for index in range(4):
        _make_fallen_log(bark, moss)


func _spawn_imported_model(resource_path: String, origin: Vector3, min_scale: float, max_scale: float) -> bool:
    var packed_scene: PackedScene = _asset_cache.get(resource_path) as PackedScene
    if packed_scene == null:
        if not ResourceLoader.exists(resource_path):
            return false
        var loaded_resource = load(resource_path)
        if not loaded_resource is PackedScene:
            push_warning("Imported environment asset is not a PackedScene: " + resource_path)
            return false
        packed_scene = loaded_resource as PackedScene
        _asset_cache[resource_path] = packed_scene

    var instance := packed_scene.instantiate()
    if not instance is Node3D:
        instance.queue_free()
        push_warning("Imported environment model root is not Node3D: " + resource_path)
        return false

    var model := instance as Node3D
    var renderable_mesh_count := 0
    var mesh_nodes := model.find_children("*", "MeshInstance3D", true, false)
    for mesh_node in mesh_nodes:
        var mesh_instance := mesh_node as MeshInstance3D
        if mesh_instance.mesh == null:
            mesh_instance.free()
        else:
            renderable_mesh_count += 1
    if renderable_mesh_count == 0:
        model.free()
        push_warning("Imported environment asset has no renderable mesh: " + resource_path)
        return false
    model.position = origin
    var uniform_scale := _rng.randf_range(min_scale, max_scale)
    model.scale = Vector3.ONE * uniform_scale
    model.rotation.y = _rng.randf_range(0.0, TAU)
    # Imported trees get a low-cost trunk collider; leaves remain non-solid.
    if _imported_tree_paths.has(resource_path):
        var imported_body := StaticBody3D.new()
        imported_body.name = "TreeTrunkCollider"
        imported_body.position = Vector3(0.0, 2.5, 0.0)
        var imported_shape := CollisionShape3D.new()
        var imported_cylinder := CylinderShape3D.new()
        imported_cylinder.radius = 0.52
        imported_cylinder.height = 5.0
        imported_shape.shape = imported_cylinder
        imported_body.add_child(imported_shape)
        model.add_child(imported_body)
    add_child(model)
    return true

func _material(color: Color, roughness_value: float) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness_value
    return material

func _find_tree_position() -> Vector2:
    for attempt in range(36):
        var point := Vector2(_rng.randf_range(-area_radius, area_radius), _rng.randf_range(-area_radius, area_radius))
        if point.length() < 9.0 or point.distance_to(Vector2(7.0, 13.0)) < 9.0:
            continue
        if absf(point.x) < 5.5 and point.y > -23.0 and point.y < 15.0:
            continue
        if _is_landmark_clear_zone(point):
            continue
        var valid := true
        for other in _tree_positions:
            if point.distance_to(other) < minimum_spacing:
                valid = false
                break
        if valid:
            return point
    return Vector2.ZERO

func _make_tree(tree_position: Vector3, bark: Material, leaves: Material, index: int) -> void:
    var tree := Node3D.new()
    tree.position = tree_position
    tree.rotation.y = _rng.randf_range(0.0, TAU)
    tree.set_meta("sway_phase", float(index) * 0.73)
    add_child(tree)

    var trunk_height := _rng.randf_range(5.5, 10.0)
    var trunk := MeshInstance3D.new()
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.16
    trunk_mesh.bottom_radius = _rng.randf_range(0.32, 0.5)
    trunk_mesh.height = trunk_height
    trunk.mesh = trunk_mesh
    trunk.material_override = bark
    trunk.position.y = trunk_height * 0.5
    tree.add_child(trunk)
    var trunk_body := StaticBody3D.new()
    trunk_body.name = "TreeTrunkCollider"
    trunk_body.position.y = trunk_height * 0.5
    var trunk_collision := CollisionShape3D.new()
    var trunk_shape := CylinderShape3D.new()
    trunk_shape.radius = trunk_mesh.bottom_radius * 0.88
    trunk_shape.height = trunk_height
    trunk_collision.shape = trunk_shape
    trunk_body.add_child(trunk_collision)
    tree.add_child(trunk_body)

    for root_index in range(2):
        var root := MeshInstance3D.new()
        var root_mesh := CylinderMesh.new()
        root_mesh.top_radius = 0.045
        root_mesh.bottom_radius = 0.19
        root_mesh.height = _rng.randf_range(1.0, 1.8)
        root.mesh = root_mesh
        root.material_override = bark
        root.position = Vector3(0, 0.13, 0.55)
        root.rotation_degrees = Vector3(-48, root_index * 90.0, _rng.randf_range(-12.0, 12.0))
        tree.add_child(root)

    for branch_index in range(3):
        var branch := MeshInstance3D.new()
        var branch_mesh := CylinderMesh.new()
        branch_mesh.top_radius = 0.045
        branch_mesh.bottom_radius = 0.13
        branch_mesh.height = _rng.randf_range(1.3, 2.3)
        branch.mesh = branch_mesh
        branch.material_override = bark
        branch.position = Vector3(_rng.randf_range(-0.55, 0.55), trunk_height * (0.42 + branch_index * 0.095), _rng.randf_range(-0.45, 0.45))
        branch.rotation_degrees = Vector3(_rng.randf_range(-48, 48), _rng.randf_range(0, 360), _rng.randf_range(-48, 48))
        tree.add_child(branch)

    for crown_index in range(4):
        var crown := MeshInstance3D.new()
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = _rng.randf_range(1.45, 2.35)
        crown_mesh.height = crown_mesh.radius * _rng.randf_range(1.3, 1.8)
        crown.mesh = crown_mesh
        crown.material_override = leaves
        crown.position = Vector3(_rng.randf_range(-1.0, 1.0), trunk_height * 0.67 + crown_index * 0.24, _rng.randf_range(-1.0, 1.0))
        crown.scale = Vector3(_rng.randf_range(0.9, 1.4), _rng.randf_range(0.8, 1.25), _rng.randf_range(0.9, 1.4))
        tree.add_child(crown)

func _make_fern(origin: Vector3, material: Material) -> void:
    var fern := Node3D.new()
    fern.position = origin
    fern.rotation.y = _rng.randf_range(0.0, TAU)
    add_child(fern)
    var frond_count := _rng.randi_range(4, 6)
    for i in range(frond_count):
        var frond := MeshInstance3D.new()
        var mesh := CapsuleMesh.new()
        mesh.radius = _rng.randf_range(0.045, 0.075)
        mesh.height = _rng.randf_range(0.8, 1.45)
        frond.mesh = mesh
        frond.material_override = material
        frond.position = Vector3(0, mesh.height * 0.35, 0)
        frond.rotation_degrees = Vector3(_rng.randf_range(-48, -22), i * (360.0 / frond_count), _rng.randf_range(-22, 22))
        fern.add_child(frond)

func _make_fallen_log(bark: Material, moss: Material) -> void:
    var log := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.25
    mesh.bottom_radius = 0.32
    mesh.height = _rng.randf_range(3.0, 5.5)
    log.mesh = mesh
    log.material_override = bark
    var log_point := Vector2.ZERO
    for attempt in range(16):
        var candidate := Vector2(_rng.randf_range(-area_radius, area_radius), _rng.randf_range(-area_radius, area_radius))
        if not _is_landmark_clear_zone(candidate):
            log_point = candidate
            break
    if log_point == Vector2.ZERO:
        log.free()
        return
    log.position = Vector3(log_point.x, 0.32, log_point.y)
    log.rotation_degrees = Vector3(0, _rng.randf_range(0, 360), 82)
    add_child(log)
    var log_body := StaticBody3D.new()
    log_body.name = "FallenLogCollider"
    log_body.position = log.position
    log_body.rotation = log.rotation
    var log_collision := CollisionShape3D.new()
    var log_shape := CylinderShape3D.new()
    log_shape.radius = 0.34
    log_shape.height = mesh.height
    log_collision.shape = log_shape
    log_body.add_child(log_collision)
    add_child(log_body)
    var moss_cap := MeshInstance3D.new()
    var cap_mesh := SphereMesh.new()
    cap_mesh.radius = 0.34
    cap_mesh.height = 0.12
    moss_cap.mesh = cap_mesh
    moss_cap.material_override = moss
    moss_cap.position = log.position + Vector3(0, 0.3, 0)
    add_child(moss_cap)


func _is_landmark_clear_zone(point: Vector2) -> bool:
    var stage_value := 1
    if get_parent() != null:
        var value: Variant = get_parent().get("stage_number")
        if value != null:
            stage_value = int(value)

    match stage_value:
        1:
            # Ranger outpost, radio relay cabin and wrecked expedition vehicle.
            if point.distance_to(Vector2(-23.0, -37.0)) < 15.0:
                return true
            if point.distance_to(Vector2(20.0, -42.0)) < 10.0:
                return true
        2:
            # Fossil excavation, broken bridge and the long valley rock wall.
            if point.distance_to(Vector2(27.0, -35.0)) < 17.0:
                return true
            if point.distance_to(Vector2(-25.0, -19.0)) < 15.0:
                return true
            if absf(point.y + 51.0) < 8.0 and absf(point.x) < 44.0:
                return true
        3:
            # The research campus spans three wings and a large central atrium.
            # The full laboratory footprint (central hall, both side wings and rear wing)
            # must stay clear of all procedural trees, rocks and undergrowth.
            if absf(point.x) < 43.0 and point.y > -66.0 and point.y < -10.0:
                return true
        4:
            # Keep the swamp pools, pump station and dead cypress row walkable.
            for pool_index in range(5):
                var pool_x := -30.0 + float(pool_index) * 15.0
                var pool_z := -28.0 - float(pool_index % 2) * 13.0
                if point.distance_to(Vector2(pool_x, pool_z)) < 10.0:
                    return true
            if point.distance_to(Vector2(27.0, -35.0)) < 15.0:
                return true
            if absf(point.y + 45.0) < 6.0 and absf(point.x) < 40.0:
                return true
        5:
            # Quarry terraces, conveyor, excavator and ore-container loading bay.
            if absf(point.y + 52.0) < 8.0 and absf(point.x) < 45.0:
                return true
            if point.distance_to(Vector2(20.0, -32.0)) < 18.0:
                return true
            if point.distance_to(Vector2(-25.0, -29.0)) < 13.0:
                return true
            if point.distance_to(Vector2(31.5, -17.0)) < 11.0:
                return true
        6:
            # Volcanic rim, lava channel, cooling walkway and containment plant.
            if absf(point.distance_to(Vector2(0.0, -36.0)) - 39.0) < 9.0:
                return true
            if absf(point.x + 8.0) < 7.0 and absf(point.y + 34.0) < 20.0:
                return true
            if point.distance_to(Vector2(22.0, -42.0)) < 14.0:
                return true
            if point.distance_to(Vector2(22.0, -25.0)) < 13.0:
                return true
    return false


# A continuous ocean surrounds every campaign sector, making the playable land
# read as an island instead of an endless flat test plane.
func _create_surrounding_ocean() -> void:
    var ocean := MeshInstance3D.new()
    ocean.name = "SurroundingOcean"
    var ocean_mesh := PlaneMesh.new()
    ocean_mesh.size = Vector2(1000.0, 1000.0)
    ocean_mesh.subdivide_width = 96
    ocean_mesh.subdivide_depth = 96
    ocean.mesh = ocean_mesh
    ocean.position = Vector3(0.0, -0.72, 0.0)

    var water_shader := Shader.new()
    water_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 deep_color : source_color = vec3(0.006, 0.035, 0.20);
uniform vec3 shallow_color : source_color = vec3(0.015, 0.24, 0.62);
uniform vec3 reflection_color : source_color = vec3(0.24, 0.55, 0.92);
uniform float wave_strength = 0.14;
void vertex() {
    float wave_a = sin(VERTEX.x * 0.12 + TIME * 0.65);
    float wave_b = cos(VERTEX.z * 0.16 + TIME * 0.48);
    VERTEX.y += (wave_a + wave_b) * wave_strength;
}
void fragment() {
    float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
    float bands = sin((UV.x + UV.y) * 80.0 + TIME * 0.35) * 0.018;
    vec3 water_color = mix(shallow_color, deep_color, 0.62 + bands);
    ALBEDO = mix(water_color, reflection_color, fresnel * 0.30);
    ROUGHNESS = 0.24;
    METALLIC = 0.12;
}
"""
    var water_material := ShaderMaterial.new()
    water_material.shader = water_shader
    ocean.material_override = water_material
    add_child(ocean)
    _create_ocean_death_zones()

    # Broken shoreline boulders now follow the expanded island perimeter.
    var shore_material := _material(Color(0.19, 0.21, 0.17), 0.96)
    var shore_moss := _material(Color(0.075, 0.13, 0.075), 1.0)
    var stage_scales := [3.75, 3.83, 3.79, 3.93, 3.89, 3.99]
    var stage_value: Variant = get_parent().get("stage_number") if get_parent() != null else null
    var stage_index := clampi(int(stage_value) if stage_value != null else 1, 1, 6)
    var shore_extent: float = 60.0 * stage_scales[stage_index - 1] - 3.0
    for side in range(4):
        for index in range(18):
            var fraction := float(index) / 17.0
            var along := lerpf(-shore_extent * 0.92, shore_extent * 0.92, fraction) + _rng.randf_range(-1.2, 1.2)
            var edge := shore_extent + _rng.randf_range(-1.5, 1.5)
            var rock := MeshInstance3D.new()
            var rock_mesh := SphereMesh.new()
            rock_mesh.radius = _rng.randf_range(1.2, 2.8)
            rock_mesh.height = rock_mesh.radius * _rng.randf_range(0.65, 1.15)
            rock.mesh = rock_mesh
            rock.material_override = shore_moss if index % 4 == 0 else shore_material
            match side:
                0: rock.position = Vector3(along, -0.02, -edge)
                1: rock.position = Vector3(along, -0.02, edge)
                2: rock.position = Vector3(-edge, -0.02, along)
                3: rock.position = Vector3(edge, -0.02, along)
            rock.scale = Vector3(_rng.randf_range(0.8, 1.7), _rng.randf_range(0.55, 1.15), _rng.randf_range(0.8, 1.7))
            add_child(rock)

func _create_ocean_death_zones() -> void:
    var stage_index := 1
    if get_parent() != null:
        var stage_value: Variant = get_parent().get("stage_number")
        if stage_value != null:
            stage_index = clampi(int(stage_value), 1, 6)
    var stage_scales := [3.75, 3.83, 3.79, 3.93, 3.89, 3.99]
    var island_half_extent: float = 60.0 * stage_scales[stage_index - 1]
    var zone_y := -2.6
    var zone_height := 2.4
    var zone_depth := 28.0

    _add_ocean_death_zone("OceanDeathZoneNorth", Vector3(1000.0, zone_height, zone_depth), Vector3(0.0, zone_y, -(island_half_extent + zone_depth * 0.5 - 2.0)))
    _add_ocean_death_zone("OceanDeathZoneSouth", Vector3(1000.0, zone_height, zone_depth), Vector3(0.0, zone_y, island_half_extent + zone_depth * 0.5 - 2.0))
    _add_ocean_death_zone("OceanDeathZoneEast", Vector3(zone_depth, zone_height, 1000.0), Vector3(island_half_extent + zone_depth * 0.5 - 2.0, zone_y, 0.0))
    _add_ocean_death_zone("OceanDeathZoneWest", Vector3(zone_depth, zone_height, 1000.0), Vector3(-(island_half_extent + zone_depth * 0.5 - 2.0), zone_y, 0.0))


func _add_ocean_death_zone(zone_name: String, dimensions: Vector3, zone_position: Vector3) -> void:
    var zone := Area3D.new()
    zone.name = zone_name
    zone.position = zone_position
    zone.collision_layer = 0
    zone.collision_mask = 1
    var collision := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = dimensions
    collision.shape = box
    zone.add_child(collision)
    zone.body_entered.connect(_on_ocean_body_entered)
    add_child(zone)


func _on_ocean_body_entered(body: Node3D) -> void:
    if not body.is_in_group("player") or not body.has_method("take_damage"):
        return
    body.call("take_damage", 10000.0)
