extends CharacterBody3D

@export var model_path: String = "res://assets/third_party/soldiers/soldiers/combat-engineer.glb"
@export_range(1.4, 2.0, 0.01) var target_height_meters: float = 1.72
@export var follow_offset: Vector2 = Vector2(-2.8, 3.5)
@export var follow_speed: float = 5.2
@export var support_range: float = 24.0
@export var support_damage: float = 7.0

var _player: Node3D
var _model_root: Node3D
var _animator: AnimationPlayer
var _fire_cooldown: float = 0.0
var _muzzle_flash: MeshInstance3D
var _muzzle_flash_timer: float = 0.0

func _ready() -> void:
    add_to_group("allies")
    var packed := load(model_path) as PackedScene
    if packed == null:
        push_error("Companion model is missing: " + model_path)
        return
    _model_root = Node3D.new()
    _model_root.name = "ImportedAlly"
    _model_root.rotation.y = PI
    add_child(_model_root)
    _model_root.add_child(packed.instantiate())
    _normalize_model_height()
    var animators := _model_root.find_children("*", "AnimationPlayer", true, false)
    if not animators.is_empty():
        _animator = animators[0] as AnimationPlayer
        _play_animation("Idle")
    _muzzle_flash = MeshInstance3D.new()
    _muzzle_flash.name = "AllyMuzzleFlash"
    var flash_mesh := SphereMesh.new()
    flash_mesh.radius = 0.10
    flash_mesh.height = 0.20
    _muzzle_flash.mesh = flash_mesh
    var flash_material := StandardMaterial3D.new()
    flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flash_material.albedo_color = Color(1.0, 0.48, 0.08)
    flash_material.emission_enabled = true
    flash_material.emission = Color(1.0, 0.22, 0.025)
    _muzzle_flash.material_override = flash_material
    _muzzle_flash.position = Vector3(0.0, 1.35, -0.55)
    _muzzle_flash.visible = false
    add_child(_muzzle_flash)
    _player = _find_player()

func _normalize_model_height() -> void:
    if DisplayServer.get_name() == "headless":
        return
    var bounds := AABB()
    var found := false
    for node in _model_root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var mesh_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
        bounds = mesh_bounds if not found else bounds.merge(mesh_bounds)
        found = true
    if not found or bounds.size.y <= 0.01:
        push_warning("Companion character has no measurable mesh bounds.")
        return
    _model_root.scale = Vector3.ONE * (target_height_meters / bounds.size.y)
    var final_bounds := AABB()
    var final_found := false
    for node in _model_root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var mesh_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
        final_bounds = mesh_bounds if not final_found else final_bounds.merge(mesh_bounds)
        final_found = true
    if final_found:
        _model_root.position.y -= final_bounds.position.y


func _find_player() -> Node3D:
    var players := get_tree().get_nodes_in_group("player")
    return players[0] as Node3D if not players.is_empty() else null

func _physics_process(delta: float) -> void:
    if not is_instance_valid(_player):
        _player = _find_player()
    _fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
    _muzzle_flash_timer = maxf(_muzzle_flash_timer - delta, 0.0)
    if is_instance_valid(_muzzle_flash):
        _muzzle_flash.visible = _muzzle_flash_timer > 0.0
    if not is_instance_valid(_player):
        return

    var desired := _player.global_transform * Vector3(follow_offset.x, 0.0, follow_offset.y)
    var to_target := desired - global_position
    to_target.y = 0.0
    var moving := to_target.length() > 2.4
    if moving:
        var direction := to_target.normalized()
        velocity.x = direction.x * follow_speed
        velocity.z = direction.z * follow_speed
        look_at(global_position + direction, Vector3.UP)
    else:
        velocity.x = move_toward(velocity.x, 0.0, follow_speed * 1.5)
        velocity.z = move_toward(velocity.z, 0.0, follow_speed * 1.5)
    if not is_on_floor():
        velocity.y -= 24.0 * delta
    else:
        velocity.y = 0.0
    move_and_slide()
    _play_animation("Run" if moving else "Idle")
    _provide_cover_fire()

func _provide_cover_fire() -> void:
    if _fire_cooldown > 0.0 or not is_instance_valid(_player):
        return
    var nearest: Node3D
    var nearest_distance := support_range
    for candidate in get_tree().get_nodes_in_group("dinosaurs"):
        var dinosaur := candidate as Node3D
        if not is_instance_valid(dinosaur) or dinosaur == self or not dinosaur.has_method("take_damage"):
            continue
        var distance := global_position.distance_to(dinosaur.global_position)
        if distance < nearest_distance:
            nearest = dinosaur
            nearest_distance = distance
    if nearest == null:
        return
    nearest.call("take_damage", support_damage)
    _fire_cooldown = 1.25
    _muzzle_flash_timer = 0.09

func _play_animation(clip: String) -> void:
    if not is_instance_valid(_animator) or not _animator.has_animation(clip):
        return
    if _animator.current_animation != clip:
        _animator.play(clip)
