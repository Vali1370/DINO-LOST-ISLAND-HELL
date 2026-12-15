extends CharacterBody3D
## CRIMSON — a huge hybrid bio-weapon that stalks before it attacks.
## The imported Meshy GLB is a static mesh (no skin or animation tracks);
## the AI and procedural fallback work without animation assets.

signal state_changed(new_state: int)
signal health_changed(current_health: float, maximum_health: float)
signal defeated

enum HuntState { PATROL, STALK, SEARCH, TELEGRAPH, POUNCE, RECOVER }

@export var model_path: String = "res://assets/monsters/crimson_biofiend.glb"
@export var model_scale: float = 2.35
@export var patrol_speed: float = 1.15
@export var stalk_speed: float = 2.0
@export var search_speed: float = 2.8
@export var attack_speed: float = 8.4
@export var attack_windup: float = 0.72
@export var pounce_duration: float = 0.58
@export var detection_range: float = 38.0
@export var close_detection_range: float = 52.0
@export var preferred_stalk_distance: float = 9.0
@export var attack_range: float = 3.2
@export var attack_damage: float = 28.0
@export var attack_cooldown: float = 2.2
@export var max_health: float = 650.0
@export var gravity: float = 20.0
@export var patrol_radius: float = 15.0
@export var search_duration: float = 7.5
@export var recover_duration: float = 2.4
@export var hearing_speed_threshold: float = 6.0

var health: float
var state: HuntState = HuntState.PATROL
var target: Node3D
var last_known_player_position: Vector3
var patrol_origin: Vector3
var patrol_goal: Vector3
var state_timer: float = 0.0
var visual_time: float = 0.0
var _model_root: Node3D
var _visual_root: Node3D
var _rng := RandomNumberGenerator.new()
var _body_mesh: MeshInstance3D
var _model_base_scale: Vector3 = Vector3.ONE
var _attack_hit_applied: bool = false
var _eye_lights: Array[OmniLight3D] = []

func _ready() -> void:
    add_to_group("dinosaurs")
    add_to_group("crimson_monsters")
    health = max_health
    patrol_origin = global_position
    _rng.randomize()
    _choose_patrol_goal()
    _find_player()
    _load_crimson_model()
    if _visual_root.get_child_count() == 0:
        _build_fallback_visual()
    health_changed.emit(health, max_health)

func _physics_process(delta: float) -> void:
    visual_time += delta
    state_timer = maxf(state_timer - delta, 0.0)
    if not is_on_floor():
        velocity.y -= gravity * delta

    if not is_instance_valid(target):
        _find_player()

    var has_target := is_instance_valid(target)
    var distance := INF
    var visible := false
    if has_target:
        distance = global_position.distance_to(target.global_position)
        visible = distance <= detection_range and _has_line_of_sight()
        if visible:
            last_known_player_position = target.global_position
        elif _player_is_making_noise(distance):
            last_known_player_position = target.global_position
            if state == HuntState.PATROL:
                _set_state(HuntState.SEARCH, search_duration)

    match state:
        HuntState.PATROL:
            _patrol(delta, visible)
        HuntState.STALK:
            _stalk(delta, distance, visible)
        HuntState.SEARCH:
            _search(delta, visible)
        HuntState.TELEGRAPH:
            _telegraph(delta)
        HuntState.POUNCE:
            _pounce(delta, distance)
        HuntState.RECOVER:
            _recover(delta, visible)

    _animate_visual(delta)
    move_and_slide()

func _find_player() -> void:
    var players := get_tree().get_nodes_in_group("player")
    if not players.is_empty():
        target = players[0] as Node3D
        if is_instance_valid(target):
            last_known_player_position = target.global_position

func _has_line_of_sight() -> bool:
    if not is_instance_valid(target):
        return false
    var from := global_position + Vector3.UP * 2.0
    var to := target.global_position + Vector3.UP * 1.0
    var query := PhysicsRayQueryParameters3D.create(from, to)
    query.exclude = [get_rid()]
    query.collide_with_areas = false
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    return hit.is_empty() or hit.get("collider") == target

func _player_is_making_noise(distance: float) -> bool:
    if not is_instance_valid(target) or distance > close_detection_range:
        return false
    if target is CharacterBody3D:
        var player_body := target as CharacterBody3D
        var horizontal_speed := Vector2(player_body.velocity.x, player_body.velocity.z).length()
        return horizontal_speed >= hearing_speed_threshold
    return false

func _patrol(delta: float, visible: bool) -> void:
    if visible:
        _set_state(HuntState.STALK)
        return
    if global_position.distance_to(patrol_goal) < 1.8:
        _choose_patrol_goal()
    _move_toward_point(patrol_goal, patrol_speed, delta)

func _stalk(delta: float, distance: float, visible: bool) -> void:
    if not is_instance_valid(target):
        _set_state(HuntState.SEARCH, search_duration)
        return
    if visible:
        last_known_player_position = target.global_position
        if distance <= attack_range * 1.55:
            _set_state(HuntState.TELEGRAPH, attack_windup)
            return
        # Shadow the player from the edge of engagement instead of charging.
        if distance > preferred_stalk_distance:
            _move_toward_point(target.global_position, stalk_speed, delta)
        else:
            _brake_horizontal(delta)
            _face_point(target.global_position)
    else:
        _set_state(HuntState.SEARCH, search_duration)

func _search(delta: float, visible: bool) -> void:
    if visible:
        _set_state(HuntState.STALK)
        return
    if state_timer <= 0.0:
        _set_state(HuntState.PATROL)
        _choose_patrol_goal()
        return
    if global_position.distance_to(last_known_player_position) > 1.6:
        _move_toward_point(last_known_player_position, search_speed, delta)
    else:
        _brake_horizontal(delta)
        rotate_y(sin(visual_time * 1.7) * delta * 0.45)

func _telegraph(delta: float) -> void:
    if not is_instance_valid(target):
        _set_state(HuntState.SEARCH, search_duration)
        return
    var distance := global_position.distance_to(target.global_position)
    if distance > attack_range * 2.1:
        _set_state(HuntState.STALK)
        return
    _brake_horizontal(delta)
    _face_point(target.global_position)
    if state_timer <= 0.0:
        _attack_hit_applied = false
        _set_state(HuntState.POUNCE, pounce_duration)

func _pounce(delta: float, distance: float) -> void:
    if not is_instance_valid(target):
        _set_state(HuntState.SEARCH, search_duration)
        return
    var direction := target.global_position - global_position
    direction.y = 0.0
    if direction.length_squared() > 0.01:
        direction = direction.normalized()
        velocity.x = move_toward(velocity.x, direction.x * attack_speed, attack_speed * 5.0 * delta)
        velocity.z = move_toward(velocity.z, direction.z * attack_speed, attack_speed * 5.0 * delta)
        _face_direction(direction)
    if distance <= attack_range and not _attack_hit_applied:
        _attack_hit_applied = true
        if target.has_method("take_damage"):
            target.take_damage(attack_damage)
    if state_timer <= 0.0:
        _set_state(HuntState.RECOVER, maxf(recover_duration, attack_cooldown))

func _recover(delta: float, visible: bool) -> void:
    _brake_horizontal(delta)
    if visible and is_instance_valid(target):
        _face_point(target.global_position)
    if state_timer <= 0.0:
        if visible:
            _set_state(HuntState.STALK)
        else:
            _set_state(HuntState.SEARCH, search_duration)

func _move_toward_point(point: Vector3, speed: float, delta: float) -> void:
    var direction := point - global_position
    direction.y = 0.0
    if direction.length_squared() < 0.01:
        _brake_horizontal(delta)
        return
    direction = direction.normalized()
    velocity.x = move_toward(velocity.x, direction.x * speed, speed * 2.2 * delta)
    velocity.z = move_toward(velocity.z, direction.z * speed, speed * 2.2 * delta)
    _face_direction(direction)

func _brake_horizontal(delta: float) -> void:
    velocity.x = move_toward(velocity.x, 0.0, 5.0 * delta)
    velocity.z = move_toward(velocity.z, 0.0, 5.0 * delta)

func _face_point(point: Vector3) -> void:
    var direction := point - global_position
    direction.y = 0.0
    _face_direction(direction.normalized())

func _face_direction(direction: Vector3) -> void:
    if direction.length_squared() > 0.001:
        var desired_yaw := atan2(-direction.x, -direction.z)
        rotation.y = lerp_angle(rotation.y, desired_yaw, 0.12)

func _choose_patrol_goal() -> void:
    var angle := _rng.randf_range(0.0, TAU)
    var radius := _rng.randf_range(5.0, patrol_radius)
    patrol_goal = patrol_origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)

func _set_state(next_state: HuntState, duration: float = 0.0) -> void:
    if state == next_state:
        return
    state = next_state
    state_timer = duration
    state_changed.emit(state)

func take_damage(amount: float) -> void:
    if health <= 0.0:
        return
    health = clampf(health - amount, 0.0, max_health)
    health_changed.emit(health, max_health)
    _flash_model()
    if health <= 0.0:
        _die()

func _die() -> void:
    defeated.emit()
    set_physics_process(false)
    var tween := create_tween()
    tween.tween_property(self, "scale:y", 0.72, 0.55).set_trans(Tween.TRANS_SINE)
    tween.tween_callback(queue_free)

func _load_crimson_model() -> void:
    _visual_root = Node3D.new()
    _visual_root.name = "CrimsonVisual"
    add_child(_visual_root)
    if not ResourceLoader.exists(model_path):
        push_warning("CRIMSON GLB not found at %s; using the in-game fallback mesh." % model_path)
        return
    var packed := load(model_path) as PackedScene
    if packed == null:
        push_warning("CRIMSON GLB could not be imported as a PackedScene; using fallback mesh.")
        return
    _model_root = Node3D.new()
    _model_root.name = "ImportedCrimsonBiofiend"
    _model_base_scale = Vector3.ONE * model_scale
    _model_root.scale = _model_base_scale
    _model_root.rotation.y = PI
    _visual_root.add_child(_model_root)
    _model_root.add_child(packed.instantiate())
    # Meshy source currently has no skin or animation tracks; it renders as a static creature.
    _body_mesh = _model_root.find_child("*", true, false) as MeshInstance3D

func _build_fallback_visual() -> void:
    var skin := _material(Color(0.22, 0.035, 0.045), 0.9)
    var armor := _material(Color(0.075, 0.018, 0.026), 0.82)
    var bone := _material(Color(0.52, 0.36, 0.28), 0.78)
    var eye := _material(Color(1.0, 0.12, 0.025), 0.3, true)
    _add_sphere("Torso", Vector3(0, 2.0, 0.15), Vector3(1.0, 1.0, 1.55), skin)
    _add_sphere("Chest", Vector3(0, 2.25, -0.65), Vector3(1.0, 1.25, 0.75), armor)
    _add_sphere("Skull", Vector3(0, 3.05, -0.85), Vector3(0.68, 0.72, 0.72), skin)
    _add_sphere("Jaw", Vector3(0, 2.72, -1.32), Vector3(0.58, 0.24, 0.62), armor)
    _add_capsule("Tail", Vector3(0, 1.75, 1.75), Vector3(0.38, 0.42, 2.1), skin)
    for side in [-1.0, 1.0]:
        _add_capsule("Arm", Vector3(side * 0.82, 2.1, -0.55), Vector3(0.25, 0.72, 0.3), skin)
        _add_capsule("Leg", Vector3(side * 0.42, 0.65, 0.12), Vector3(0.38, 0.85, 0.42), armor)
        _add_sphere("Eye", Vector3(side * 0.43, 3.12, -1.37), Vector3(0.11, 0.12, 0.09), eye)
        _add_cone("Claw", Vector3(side * 0.9, 1.65, -0.95), 0.11, 0.55, bone)
        var light := OmniLight3D.new()
        light.position = Vector3(side * 0.43, 3.12, -1.45)
        light.light_color = Color(1.0, 0.06, 0.015)
        light.light_energy = 0.45
        light.omni_range = 3.0
        _visual_root.add_child(light)
        _eye_lights.append(light)
    for index in range(7):
        var z := -0.95 + float(index) * 0.36
        _add_cone("DorsalSpine", Vector3(0, 2.95, z), 0.16, 0.42, bone)

func _add_sphere(node_name: String, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := SphereMesh.new()
    instance.mesh = mesh
    instance.position = pos
    instance.scale = dimensions
    instance.material_override = material
    _visual_root.add_child(instance)

func _add_capsule(node_name: String, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := CapsuleMesh.new()
    instance.mesh = mesh
    instance.position = pos
    instance.scale = dimensions
    instance.material_override = material
    _visual_root.add_child(instance)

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
    _visual_root.add_child(instance)

func _material(color: Color, roughness: float, glow: bool = false) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    if glow:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 1.1
    return material

func _animate_visual(_delta: float) -> void:
    var phase := visual_time * 1.8
    if is_instance_valid(_model_root):
        _model_root.position.y = sin(phase) * 0.035
        _model_root.scale = _model_base_scale
        _model_root.rotation.x = 0.0
        _model_root.rotation.z = 0.0
        match state:
            HuntState.STALK, HuntState.SEARCH:
                _model_root.scale.y = _model_base_scale.y * (0.97 + sin(phase * 0.65) * 0.012)
            HuntState.TELEGRAPH:
                _model_root.scale.y = _model_base_scale.y * 0.91
                _model_root.rotation.x = -0.07
            HuntState.POUNCE:
                _model_root.rotation.x = 0.11
                _model_root.position.y += 0.08
            HuntState.RECOVER:
                _model_root.rotation.z = sin(phase * 2.0) * 0.025
    elif is_instance_valid(_visual_root):
        _visual_root.position.y = sin(phase) * 0.035
        _visual_root.rotation.z = sin(visual_time * 0.8) * 0.012
        if state == HuntState.TELEGRAPH:
            _visual_root.scale = Vector3(1.0, 0.93, 1.04)
        elif state == HuntState.POUNCE:
            _visual_root.scale = Vector3(1.04, 1.03, 0.96)
        else:
            _visual_root.scale = Vector3.ONE

func _flash_model() -> void:
    if not is_instance_valid(_visual_root):
        return
    var meshes := _visual_root.find_children("*", "MeshInstance3D", true, false)
    for item in meshes:
        var mesh_instance := item as MeshInstance3D
        mesh_instance.material_overlay = _material(Color(1.0, 0.28, 0.2), 0.5, true)
    var timer := get_tree().create_timer(0.12)
    timer.timeout.connect(func():
        if is_instance_valid(_visual_root):
            for item in _visual_root.find_children("*", "MeshInstance3D", true, false):
                (item as MeshInstance3D).material_overlay = null
    )
