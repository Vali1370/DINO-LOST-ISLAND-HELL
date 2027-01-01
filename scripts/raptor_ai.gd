extends CharacterBody3D

@export var model_path: String = "res://assets/dinosaurs/velociraptor.glb"
@export var model_scale: float = 1.0
@export_range(0.4, 6.0, 0.1) var target_height_meters: float = 2.0
@export var move_speed: float = 3.25
@export var detection_range: float = 24.0
@export var attack_range: float = 2.0
@export var attack_damage: float = 12.0
@export var attack_cooldown: float = 1.35
@export var gravity: float = 18.0
@export var alert_distance: float = 11.0
@export var alert_duration: float = 16.0
@export var wander_radius: float = 9.0
@export var max_health: float = 360.0

var target: Node3D
var attack_timer: float = 0.0
var health: float = 360.0
var _alert_timer: float = 0.0
var _home_position: Vector3
var _wander_target: Vector3
var _wander_timer: float = 0.0
var _rng := RandomNumberGenerator.new()
@export_range(10.0, 180.0, 5.0) var corpse_lifetime_seconds: float = 60.0
var is_dead: bool = false
var _visual_time: float = 0.0
var _left_leg: Node3D
var _right_leg: Node3D
var _tail: Node3D
var _jaw: Node3D
var _body: Node3D
var _head: Node3D
var _is_attacking := false
var _hit_flash_timer: float = 0.0
var _hit_overlay: StandardMaterial3D
var _using_imported_model := false
var _model_animation_player: AnimationPlayer
var _flash_meshes: Array[MeshInstance3D] = []
var _ambient_call_timer: float = 5.0
var _footstep_timer: float = 0.0

func _ready() -> void:
    add_to_group("dinosaurs")
    _rng.randomize()
    _home_position = global_position
    _wander_target = global_position
    health = max_health
    _left_leg = get_node_or_null("LeftLeg")
    _right_leg = get_node_or_null("RightLeg")
    _body = get_node_or_null("Body")
    _head = get_node_or_null("Head")
    _using_imported_model = _load_imported_raptor()
    _fit_collision_to_species()
    if _using_imported_model:
        for legacy_name in ["Body", "Head", "LeftLeg", "RightLeg"]:
            var legacy_node := get_node_or_null(legacy_name)
            if legacy_node is Node3D:
                (legacy_node as Node3D).visible = false
    else:
        _build_dinosaur_details()
    _collect_flash_meshes()
    _hit_overlay = StandardMaterial3D.new()
    _hit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _hit_overlay.albedo_color = Color(1.0, 0.82, 0.62, 1.0)
    _hit_overlay.emission_enabled = true
    _hit_overlay.emission = Color(1.0, 0.32, 0.12)
    _hit_overlay.emission_energy_multiplier = 1.8
    _ambient_call_timer = randf_range(3.0, 8.0)
    var players := get_tree().get_nodes_in_group("player")
    if not players.is_empty():
        target = players[0] as Node3D

func _physics_process(delta: float) -> void:
    _visual_time += delta
    _hit_flash_timer = maxf(_hit_flash_timer - delta, 0.0)
    if _hit_flash_timer <= 0.0:
        for mesh_instance in _flash_meshes:
            if is_instance_valid(mesh_instance):
                mesh_instance.material_overlay = null
    attack_timer = maxf(attack_timer - delta, 0.0)
    if not is_on_floor():
        velocity.y -= gravity * delta
    if not is_instance_valid(target):
        var players := get_tree().get_nodes_in_group("player")
        if not players.is_empty():
            target = players[0] as Node3D
    var moving := false
    _ambient_call_timer -= delta
    _footstep_timer = maxf(_footstep_timer - delta, 0.0)
    _alert_timer = maxf(_alert_timer - delta, 0.0)
    if is_instance_valid(target):
        var offset := target.global_position - global_position
        var distance := offset.length()
        # Wild dinosaurs remain calm at a distance. They become hostile only
        # after a close approach or when the player attacks them.
        if distance <= alert_distance:
            _alert_timer = maxf(_alert_timer, 2.5)
        if _alert_timer > 0.0 and distance <= detection_range:
            if _ambient_call_timer <= 0.0:
                DinosaurAudio.play_dinosaur_sound(_species_call_kind(), global_position)
                _ambient_call_timer = randf_range(8.0, 15.0)
            var flat_direction := Vector3(offset.x, 0.0, offset.z).normalized()
            if distance > attack_range:
                velocity.x = flat_direction.x * move_speed
                velocity.z = flat_direction.z * move_speed
                moving = true
                if flat_direction.length() > 0.01:
                    look_at(global_position + flat_direction, Vector3.UP)
            else:
                velocity.x = move_toward(velocity.x, 0.0, move_speed * 2.0)
                velocity.z = move_toward(velocity.z, 0.0, move_speed * 2.0)
                if attack_timer <= 0.0:
                    _attack_player()
                    attack_timer = attack_cooldown
        else:
            _wander_timer -= delta
            if _wander_timer <= 0.0 or global_position.distance_to(_wander_target) < 1.8:
                var angle := _rng.randf_range(0.0, TAU)
                var radius := _rng.randf_range(2.0, wander_radius)
                _wander_target = _home_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
                _wander_timer = _rng.randf_range(3.0, 7.0)
            var roam := _wander_target - global_position
            roam.y = 0.0
            if roam.length() > 1.8:
                var roam_direction := roam.normalized()
                velocity.x = roam_direction.x * move_speed * 0.32
                velocity.z = roam_direction.z * move_speed * 0.32
                moving = true
                look_at(global_position + roam_direction, Vector3.UP)
            else:
                velocity.x = move_toward(velocity.x, 0.0, move_speed)
                velocity.z = move_toward(velocity.z, 0.0, move_speed)
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed)
        velocity.z = move_toward(velocity.z, 0.0, move_speed)
    if moving and _footstep_timer <= 0.0 and is_instance_valid(target) and global_position.distance_to(target.global_position) < 18.0:
        DinosaurAudio.play_dinosaur_sound("footstep", global_position)
        _footstep_timer = 0.72
    _animate_dinosaur(delta, moving)
    move_and_slide()

func _load_imported_raptor() -> bool:
    var model_scene := load(model_path) as PackedScene
    if model_scene == null:
        push_warning("Animated Velociraptor asset is missing; using procedural fallback.")
        return false
    var model_root := Node3D.new()
    model_root.name = "ImportedRaptor"
    model_root.rotation.y = PI
    model_root.scale = Vector3.ONE
    var model_instance := model_scene.instantiate()
    model_root.add_child(model_instance)
    var visible_meshes := model_root.find_children("*", "MeshInstance3D", true, false)
    var renderable_mesh_count := 0
    for mesh_node in visible_meshes:
        var mesh_instance := mesh_node as MeshInstance3D
        if mesh_instance.mesh == null:
            mesh_instance.free()
        else:
            # Some imported GLBs carry hidden mesh flags from their authoring scene.
            # The gameplay capsule must never remain active while the dinosaur is invisible.
            mesh_instance.visible = true
            renderable_mesh_count += 1
    if renderable_mesh_count == 0:
        push_warning("Dinosaur asset contains no renderable MeshInstance3D: " + model_path)
        model_root.free()
        return false
    # Attach the imported GLB only after confirming that it contains renderable geometry.
    add_child(model_root)
    _normalize_model_height(model_root)
    var players := model_root.find_children("*", "AnimationPlayer", true, false)
    if not players.is_empty():
        _model_animation_player = players[0] as AnimationPlayer
        _play_model_animation("Idle")
    else:
        push_warning("Imported Velociraptor has no AnimationPlayer; displaying its static mesh.")
    return true


func _normalize_model_height(model_root: Node3D) -> void:
    # Godot's headless dummy renderer has no mesh RIDs, so get_aabb() emits
    # renderer errors even for valid imported resources. Device builds use the
    # real renderer and perform the full visual normalization below.
    if DisplayServer.get_name() == "headless":
        return
    var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
    var bounds := AABB()
    var has_bounds := false
    for node in meshes:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var world_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
        bounds = world_bounds if not has_bounds else bounds.merge(world_bounds)
        has_bounds = true
    if not has_bounds or bounds.size.y <= 0.01:
        push_warning("Could not determine imported dinosaur height: " + model_path)
        return
    var desired_height := maxf(target_height_meters, 0.4) * maxf(model_scale, 0.01)
    # The source GLB's animated pose bounds are narrower than its bind-pose import bounds.
    # Apply a visual-only calibration so the live animated silhouette reaches the
    # intended world height; the gameplay capsule remains at target_height_meters.
    # The 1.11 calibration was measured for the animated Quaternius Velociraptor only.
    # Applying it to every species inflated herbivores (for example, Stage 2 Triceratops).
    var visual_correction := 1.21 if model_path.get_file().to_lower() == "velociraptor.glb" else 1.0
    model_root.scale = Vector3.ONE * (desired_height / bounds.size.y) * visual_correction
    var grounded_bounds := AABB()
    var has_grounded_bounds := false
    for node in meshes:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var world_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
        grounded_bounds = world_bounds if not has_grounded_bounds else grounded_bounds.merge(world_bounds)
        has_grounded_bounds = true
    if has_grounded_bounds:
        model_root.position.y -= grounded_bounds.position.y

func _fit_collision_to_species() -> void:
    var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
    if collision == null:
        return
    var species_height := maxf(target_height_meters, 0.4) * maxf(model_scale, 0.01)
    var capsule := CapsuleShape3D.new()
    capsule.height = species_height
    capsule.radius = clampf(species_height * 0.19, 0.12, 0.82)
    collision.shape = capsule
    collision.position.y = species_height * 0.5

func _collect_flash_meshes() -> void:
    _flash_meshes.clear()
    var found := find_children("*", "MeshInstance3D", true, false)
    for node in found:
        if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
            _flash_meshes.append(node as MeshInstance3D)


func _play_model_animation(animation_name: String) -> void:
    if not is_instance_valid(_model_animation_player):
        return
    if _model_animation_player.has_animation(animation_name) and _model_animation_player.current_animation != animation_name:
        _model_animation_player.play(animation_name, 0.18)

func _build_dinosaur_details() -> void:
    var hide := _make_skin_material()
    if is_instance_valid(_body):
        _body.material_override = hide
    if is_instance_valid(_head):
        _head.material_override = hide
    var ridge_mat := _make_material(Color(0.055, 0.085, 0.055), 0.92)
    var belly_mat := _make_material(Color(0.34, 0.29, 0.19), 0.95)
    var mouth_mat := _make_material(Color(0.12, 0.025, 0.018), 0.8)
    var tooth_mat := _make_material(Color(0.82, 0.77, 0.58), 0.55)
    var eye_mat := _make_material(Color(1.0, 0.48, 0.055), 0.35, true)
    var pupil_mat := _make_material(Color(0.012, 0.008, 0.004), 0.25)

    _add_sphere("Throat", Vector3(0, 0.92, -0.65), Vector3(0.28, 0.25, 0.55), belly_mat)
    _add_capsule("Snout", Vector3(0, 1.22, -0.91), Vector3(0.17, 0.15, 0.62), hide)
    _add_sphere("LowerJaw", Vector3(0, 1.04, -0.82), Vector3(0.19, 0.09, 0.48), mouth_mat)
    _jaw = Node3D.new()
    _jaw.name = "JawPivot"
    _jaw.position = Vector3(0, 1.12, -0.72)
    add_child(_jaw)
    _add_sphere_to(_jaw, "Jaw", Vector3(0, -0.08, -0.2), Vector3(0.18, 0.075, 0.42), hide)
    for side in [-1.0, 1.0]:
        _add_sphere("EyeSocket", Vector3(side * 0.205, 1.34, -0.67), Vector3(0.09, 0.085, 0.07), ridge_mat)
        _add_sphere("Eye", Vector3(side * 0.255, 1.36, -0.71), Vector3(0.045, 0.052, 0.035), eye_mat)
        _add_sphere("Pupil", Vector3(side * 0.281, 1.36, -0.735), Vector3(0.018, 0.038, 0.018), pupil_mat)
        _add_capsule("Arm", Vector3(side * 0.34, 0.88, -0.36), Vector3(0.075, 0.25, 0.08), hide)
        for claw_index in range(2):
            _add_cone("HandClaw", Vector3(side * (0.36 + claw_index * 0.045), 0.75, -0.48), 0.035, 0.17, tooth_mat)
    for i in range(8):
        var z := -0.45 + i * 0.22
        _add_cone("DorsalSpine", Vector3(0, 1.12 + (1.0 - absf(i - 3.5) / 5.0) * 0.08, z), 0.11, 0.24, ridge_mat)
    _tail = Node3D.new()
    _tail.name = "TailRig"
    _tail.position = Vector3(0, 0.82, 0.42)
    add_child(_tail)
    _add_capsule_to(_tail, "TailBase", Vector3(0, 0.0, 0.7), Vector3(0.22, 0.2, 0.95), hide)
    _add_capsule_to(_tail, "TailTip", Vector3(0, 0.0, 1.55), Vector3(0.095, 0.09, 0.85), hide)
    for i in range(5):
        _add_sphere("SkinScale", Vector3(0, 1.02, 0.35 + i * 0.13), Vector3(0.44, 0.16, 0.12), ridge_mat)
    # Irregular armored scutes along the flanks add a layered reptilian silhouette.
    for side in [-1.0, 1.0]:
        for i in range(9):
            var z := -0.55 + i * 0.19
            var y := 0.78 + sin(float(i) * 0.72) * 0.09
            var scale_size := Vector3(0.055, 0.075 + (i % 3) * 0.018, 0.09)
            _add_sphere("FlankScute", Vector3(side * 0.405, y, z), scale_size, ridge_mat if i % 2 == 0 else hide)
        for toe in range(3):
            _add_cone("FootClaw", Vector3(side * (0.25 + toe * 0.045), 0.12, -0.12), 0.045, 0.22, tooth_mat)
    # Small irregular dorsal knobs break up the smooth primitive silhouette.
    for i in range(13):
        var z := -0.5 + i * 0.16
        _add_sphere("DorsalNodule", Vector3(_rng_side(i) * 0.12, 1.08, z), Vector3(0.075, 0.09, 0.085), ridge_mat)

func _animate_dinosaur(delta: float, moving: bool) -> void:
    if _using_imported_model:
        if not _is_attacking:
            _play_model_animation("Run" if moving else "Idle")
        return
    var speed_factor := 1.0 if moving else 0.22
    var stride := sin(_visual_time * (10.5 if moving else 2.0)) * speed_factor
    if is_instance_valid(_left_leg):
        _left_leg.rotation.x = stride * 0.48
    if is_instance_valid(_right_leg):
        _right_leg.rotation.x = -stride * 0.48
    if is_instance_valid(_tail):
        _tail.rotation.y = sin(_visual_time * 3.0) * 0.18
        _tail.rotation.x = sin(_visual_time * 2.2) * 0.055
    if is_instance_valid(_head):
        _head.rotation.x = sin(_visual_time * 2.4) * 0.035 - (0.12 if _is_attacking else 0.0)
    if is_instance_valid(_body):
        _body.position.y = 0.82 + (absf(stride) * 0.055 if moving else sin(_visual_time * 1.6) * 0.012)
        _body.rotation.x = -0.035 if moving else 0.0
    if is_instance_valid(_jaw):
        _jaw.rotation.x = -0.12 - (0.3 if _is_attacking else 0.0) + sin(_visual_time * 2.0) * 0.025

func _species_call_kind() -> String:
    var species := model_path.get_file().get_basename().to_lower()
    if species.contains("tyrannosaurus") or species.contains("t-rex") or species.contains("giganotosaurus") or species.contains("spinosaurus"):
        return "roar_trex"
    if species.contains("triceratops") or species.contains("stegosaurus") or species.contains("brachiosaurus") or species.contains("ankylosaurus") or species.contains("parasaurolophus") or species.contains("diplodocus"):
        return "roar_herbivore"
    return "roar_raptor"


func _attack_player() -> void:
    _is_attacking = true
    DinosaurAudio.play_dinosaur_sound(_species_call_kind(), global_position)
    if _using_imported_model:
        _play_model_animation("Roar")
    if is_instance_valid(target):
        var charge := (target.global_position - global_position).normalized()
        velocity.x = charge.x * 4.2
        velocity.z = charge.z * 4.2
    if target and target.has_method("take_damage"):
        target.take_damage(attack_damage)
    var tween := create_tween()
    tween.tween_interval(0.28)
    tween.tween_callback(func():
        _is_attacking = false
        if _using_imported_model:
            _play_model_animation("Idle")
    )

func set_alert(duration: float = 16.0) -> void:
    _alert_timer = maxf(_alert_timer, duration)

func take_damage(amount: float) -> void:
    if is_dead:
        return
    set_alert(alert_duration)
    _alert_nearby_pack_members()
    DinosaurAudio.play_dinosaur_sound("hurt", global_position)
    health -= amount
    for mesh_instance in _flash_meshes:
        if is_instance_valid(mesh_instance):
            mesh_instance.material_overlay = _hit_overlay
    _hit_flash_timer = 0.11
    if is_instance_valid(target):
        var recoil := (global_position - target.global_position).normalized()
        velocity.x += recoil.x * 2.4
        velocity.z += recoil.z * 2.4
    print("RAPTOR HIT. HEALTH: ", health)
    if health <= 0.0:
        _die_and_leave_corpse()

func _alert_nearby_pack_members() -> void:
    for candidate in get_tree().get_nodes_in_group("dinosaurs"):
        if candidate == self or not is_instance_valid(candidate):
            continue
        if candidate.has_method("set_alert") and global_position.distance_to(candidate.global_position) < 22.0:
            candidate.call("set_alert", 10.0)

func _create_blood_pool() -> void:
    var blood := MeshInstance3D.new()
    blood.name = "DinosaurBloodPool"
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.48
    mesh.bottom_radius = 0.48
    mesh.height = 0.012
    blood.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.19, 0.012, 0.008, 0.88)
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.roughness = 0.92
    blood.material_override = material
    blood.position = Vector3(0.0, 0.025, 0.0)
    blood.scale = Vector3(1.0, 1.0, 0.72)
    get_parent().add_child(blood)
    blood.global_position = global_position + Vector3(0.0, 0.025, 0.0)

func _die_and_leave_corpse() -> void:
    if is_dead:
        return
    is_dead = true
    _create_blood_pool()
    DinosaurAudio.play_dinosaur_sound("death", global_position)
    velocity = Vector3.ZERO
    set_physics_process(false)
    collision_layer = 0
    collision_mask = 0
    var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
    if collision != null:
        collision.set_deferred("disabled", true)
    if _using_imported_model and is_instance_valid(_model_animation_player) and _model_animation_player.has_animation("Death"):
        _model_animation_player.play("Death")
    var fall := create_tween()
    fall.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    fall.tween_property(self, "rotation:z", rotation.z + deg_to_rad(78.0), 0.62)
    fall.parallel().tween_property(self, "position:y", maxf(position.y, 0.0) + 0.12, 0.62)
    # Keep the body visible as a corpse; remove it only after a generous cleanup delay.
    get_tree().create_timer(corpse_lifetime_seconds).timeout.connect(queue_free)

func _rng_side(index: int) -> float:
    return -1.0 if index % 2 == 0 else 1.0

func _make_skin_material() -> ShaderMaterial:
    var skin_shader := load("res://shaders/dinosaur_skin.gdshader") as Shader
    var skin := ShaderMaterial.new()
    skin.shader = skin_shader
    skin.set_shader_parameter("base_color", Color(0.12, 0.18, 0.105, 1.0))
    skin.set_shader_parameter("scale_color", Color(0.025, 0.065, 0.035, 1.0))
    skin.set_shader_parameter("scale_frequency", 38.0)
    skin.set_shader_parameter("scale_strength", 0.34)
    skin.set_shader_parameter("roughness_value", 0.88)
    return skin

func _make_material(color: Color, roughness_value: float, glow: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness_value
    if glow:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 0.35
    return material

func _add_sphere(node_name: String, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    _add_sphere_to(self, node_name, pos, dimensions, material)

func _add_sphere_to(parent: Node3D, node_name: String, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    instance.mesh = mesh
    instance.scale = dimensions * 2.0
    instance.position = pos
    instance.material_override = material
    parent.add_child(instance)

func _add_capsule(node_name: String, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    _add_capsule_to(self, node_name, pos, dimensions, material)

func _add_capsule_to(parent: Node3D, node_name: String, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    instance.mesh = mesh
    instance.scale = dimensions * 2.0
    instance.position = pos
    instance.material_override = material
    parent.add_child(instance)

func _add_cone(node_name: String, pos: Vector3, radius: float, height: float, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.0
    mesh.bottom_radius = radius
    mesh.height = height
    instance.mesh = mesh
    instance.position = pos
    instance.material_override = material
    add_child(instance)
