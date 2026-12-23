extends Node3D

@export var model_path: String = "res://assets/dinosaurs/showcase/pteranodon.glb"
@export var flight_center: Vector3 = Vector3(0.0, 0.0, -30.0)
@export var flight_radius: float = 25.0
@export var flight_altitude: float = 13.0
@export var orbit_speed: float = 0.16
@export var swoop_speed: float = 10.5
@export var swoop_damage: float = 14.0

var _model_root: Node3D
var _animation_player: AnimationPlayer
var _phase: float = 0.0
var _call_timer: float = 8.0
var _swoop_cooldown: float = 18.0
var _swoop_timer: float = 0.0
var _swoop_hit: bool = false
var _target: Node3D

func _ready() -> void:
    name = "PteranodonFlyby"
    add_to_group("flying_creatures")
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
    var players := get_tree().get_nodes_in_group("player")
    if not players.is_empty():
        _target = players[0] as Node3D
    var animators := _model_root.find_children("*", "AnimationPlayer", true, false)
    if not animators.is_empty():
        _animation_player = animators[0] as AnimationPlayer
        if _animation_player.has_animation("Flap"):
            _animation_player.play("Flap")
        elif _animation_player.has_animation("Glide"):
            _animation_player.play("Glide")
    position = flight_center + Vector3(flight_radius, flight_altitude, 0.0)

func _process(delta: float) -> void:
    if not is_instance_valid(_model_root):
        return
    _phase += delta * orbit_speed
    _call_timer -= delta
    _swoop_cooldown -= delta
    if not is_instance_valid(_target):
        var players := get_tree().get_nodes_in_group("player")
        if not players.is_empty():
            _target = players[0] as Node3D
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
        if is_instance_valid(_target) and _swoop_cooldown <= 0.0 and global_position.distance_to(_target.global_position) < 32.0:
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
