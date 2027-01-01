extends Node3D

@export var model_path: String = "res://assets/dinosaurs/showcase/pteranodon.glb"
@export var flight_center: Vector3 = Vector3(0.0, 0.0, -30.0)
@export var flight_radius: float = 25.0
@export var flight_altitude: float = 13.0
@export var orbit_speed: float = 0.16
@export var swoop_speed: float = 8.0
@export var swoop_damage: float = 8.0
@export var max_health: float = 220.0
@export var alert_distance: float = 12.0

var _model_root: Node3D
var _animation_player: AnimationPlayer
var _phase: float = 0.0
var _call_timer: float = 8.0
var _swoop_cooldown: float = 18.0
var _swoop_timer: float = 0.0
var _swoop_hit: bool = false
var _target: Node3D
var health: float = 120.0
var _hit_flash_timer: float = 0.0
var _alerted: bool = false
var _alert_timer: float = 0.0
var _hit_material := StandardMaterial3D.new()
var _flash_meshes: Array[MeshInstance3D] = []

func _ready() -> void:
    name = "PteranodonFlyby"
    add_to_group("flying_creatures")
    add_to_group("dinosaurs")
    health = max_health
    _hit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _hit_material.albedo_color = Color(1.0, 0.72, 0.5, 1.0)
    _hit_material.emission_enabled = true
    _hit_material.emission = Color(1.0, 0.25, 0.08)
    _phase = randf() * TAU
    _call_timer = randf_range(4.0, 9.0)
    var scene := load(model_path) as PackedScene
    if scene == null:
        push_error("Pteranodon model is missing: " + model_path)
        return
    _model_root = Node3D.new()
    _model_root.name = "ImportedPteranodon"
    _model_root.rotation.y = PI
    add_child(_model_root)
    _model_root.add_child(scene.instantiate())
    # The collision body is serialized in PteranodonFlyby.tscn so it exists
    # before runtime scripts, animation and raycasts begin.
    var hit_body := get_node_or_null("PteranodonHitBody") as StaticBody3D
    var hit_shape := hit_body.get_node_or_null("CollisionShape3D") as CollisionShape3D if hit_body != null else null
    if hit_shape == null or hit_shape.shape == null:
        push_error("Pteranodon scene is missing its serialized physics hitbox.")
    _flash_meshes.clear()
    for mesh_node in _model_root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := mesh_node as MeshInstance3D
        if mesh_instance.mesh != null:
            _flash_meshes.append(mesh_instance)
    var animators := _model_root.find_children("*", "AnimationPlayer", true, false)
    if not animators.is_empty():
        _animation_player = animators[0] as AnimationPlayer
        if _animation_player.has_animation("Flap"):
            _animation_player.play("Flap")
        elif _animation_player.has_animation("Glide"):
            _animation_player.play("Glide")
    position = flight_center + Vector3(flight_radius, flight_altitude, 0.0)
    _refresh_player_target()

func _refresh_player_target() -> void:
    # A scene can contain temporary or companion player nodes. Select the
    # nearest valid player rather than whichever node happened to enter the
    # group first; this also makes target acquisition stable after respawns.
    var nearest: Node3D = null
    var nearest_distance := INF
    for candidate in get_tree().get_nodes_in_group("player"):
        if not is_instance_valid(candidate) or not candidate is Node3D:
            continue
        var player := candidate as Node3D
        var distance := global_position.distance_squared_to(player.global_position)
        if distance < nearest_distance:
            nearest = player
            nearest_distance = distance
    _target = nearest

func _process(delta: float) -> void:
    if not is_instance_valid(_model_root):
        return
    _phase += delta * orbit_speed
    _hit_flash_timer = maxf(_hit_flash_timer - delta, 0.0)
    if _hit_flash_timer <= 0.0:
        for mesh_instance in _flash_meshes:
            if is_instance_valid(mesh_instance):
                mesh_instance.material_overlay = null
    _call_timer -= delta
    _swoop_cooldown -= delta
    if not is_instance_valid(_target):
        _refresh_player_target()
    _update_alert_state(delta)
    var desired := flight_center + Vector3(cos(_phase) * flight_radius, flight_altitude + sin(_phase * 1.7) * 1.4, sin(_phase) * flight_radius)
    if _swoop_timer > 0.0 and is_instance_valid(_target):
        _swoop_timer -= delta
        var dive_target := _target.global_position + Vector3(0.0, 2.0, 0.0)
        global_position = global_position.move_toward(dive_target, swoop_speed * delta)
        if not _swoop_hit and global_position.distance_to(_target.global_position) < 3.0:
            _swoop_hit = true
            if _target.has_method("take_damage"):
                _target.call("take_damage", swoop_damage)
        if _swoop_timer <= 0.0:
            _swoop_cooldown = 22.0
            if is_instance_valid(_animation_player):
                if _animation_player.has_animation("Glide"):
                    _animation_player.play("Glide")
                elif _animation_player.has_animation("Flap"):
                    _animation_player.play("Flap")
    else:
        global_position = global_position.lerp(desired, clampf(delta * 1.15, 0.0, 1.0))
        if _alerted and is_instance_valid(_target) and _swoop_cooldown <= 0.0 and global_position.distance_to(_target.global_position) < 25.0:
            _swoop_timer = 2.8
            _swoop_hit = false
            if is_instance_valid(_animation_player) and _animation_player.has_animation("Bank"):
                _animation_player.play("Bank")
    var direction := Vector3.ZERO
    if _swoop_timer > 0.0 and is_instance_valid(_target):
        direction = (_target.global_position - global_position).normalized()
    else:
        direction = Vector3(-sin(_phase), 0.0, cos(_phase)).normalized()
    if direction.length() > 0.01:
        look_at(global_position + direction, Vector3.UP)
    if _call_timer <= 0.0:
        DinosaurAudio.play_dinosaur_sound("pteranodon_call", global_position)
        _call_timer = randf_range(12.0, 19.0)

func _update_alert_state(delta: float) -> void:
    _alert_timer = maxf(_alert_timer - delta, 0.0)
    if is_instance_valid(_target):
        var distance := global_position.distance_to(_target.global_position)
        # A close approach is enough to startle the flyer. If the player leaves,
        # it calms down after a short memory window instead of attacking forever.
        if distance <= alert_distance:
            _alert_timer = maxf(_alert_timer, 8.0)
    _alerted = _alert_timer > 0.0

func set_alert(duration: float = 10.0) -> void:
    _alert_timer = maxf(_alert_timer, duration)
    _alerted = _alert_timer > 0.0

func take_damage(amount: float) -> void:
    if health <= 0.0 or amount <= 0.0:
        return
    set_alert(14.0)
    health = maxf(health - amount, 0.0)
    _hit_flash_timer = 0.16
    for mesh_instance in _flash_meshes:
        if is_instance_valid(mesh_instance):
            mesh_instance.material_overlay = _hit_material
    if health <= 0.0:
        _leave_blood_mark()
        set_process(false)
        var hit_body := get_node_or_null("PteranodonHitBody") as StaticBody3D
        if hit_body != null:
            hit_body.queue_free()
        get_tree().create_timer(50.0).timeout.connect(queue_free)

func _leave_blood_mark() -> void:
    var blood := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.42
    mesh.bottom_radius = 0.42
    mesh.height = 0.012
    blood.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.19, 0.012, 0.008, 0.88)
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    blood.material_override = material
    get_parent().add_child(blood)
    blood.global_position = global_position + Vector3(0.0, 0.025, 0.0)
