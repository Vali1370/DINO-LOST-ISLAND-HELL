extends CharacterBody3D

@export var model_path: String = "res://assets/vehicles/light_utility_4x4.glb"
@export var max_forward_speed: float = 17.0
@export var max_reverse_speed: float = 6.5
@export var acceleration: float = 10.0
@export var braking: float = 16.0
@export var steering_rate: float = 1.35

var _driver: CharacterBody3D
var _driver_original_parent: Node
var _driver_collision: CollisionShape3D
var _model_root: Node3D
var _enter_area: Area3D
var _speed: float = 0.0
var _wheel_nodes: Array[Node3D] = []
var _wheel_spin: float = 0.0
var _steering_angle: float = 0.0
var _exit_key_requested: bool = false

func _unhandled_key_input(event: InputEvent) -> void:
    if _driver != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
        _exit_key_requested = true

func _ready() -> void:
    add_to_group("vehicles")
    _enter_area = get_node_or_null("EnterArea") as Area3D
    if is_instance_valid(_enter_area):
        _enter_area.body_entered.connect(_on_enter_area_body_entered)
        _enter_area.body_exited.connect(_on_enter_area_body_exited)
    var packed := load(model_path) as PackedScene
    if packed == null:
        push_error("Driveable vehicle model is missing: " + model_path)
        return
    _model_root = Node3D.new()
    _model_root.name = "ImportedLightUtility4x4"
    _model_root.rotation.y = PI
    add_child(_model_root)
    _model_root.add_child(packed.instantiate())
    for node in _model_root.find_children("*", "Node3D", true, false):
        var wheel_name := node.name.to_lower()
        if wheel_name.contains("wheel"):
            _wheel_nodes.append(node as Node3D)

func _on_enter_area_body_entered(body: Node3D) -> void:
    if _driver != null or not body.is_in_group("player") or not body.has_method("set_interaction_prompt"):
        return
    body.call("set_interaction_prompt",
        GameSettings.localized("DRIVE 4x4", "سوار خودروی چهارچرخ شوید"),
        Callable(self, "_enter_vehicle"))

func _on_enter_area_body_exited(body: Node3D) -> void:
    if body.is_in_group("player") and body.has_method("clear_interaction_prompt"):
        body.call("clear_interaction_prompt", Callable(self, "_enter_vehicle"))

func _enter_vehicle(body: Node3D) -> void:
    if _driver != null or not is_instance_valid(body):
        return
    _driver = body as CharacterBody3D
    if _driver == null:
        return
    _driver_original_parent = _driver.get_parent()
    _driver_collision = _driver.get_node_or_null("CollisionShape3D") as CollisionShape3D
    if is_instance_valid(_driver_collision):
        _driver_collision.set_deferred("disabled", true)
    _driver.reparent(self)
    # Keep the character mesh visible in the cabin instead of hiding the whole
    # player node. The camera remains attached to the player for a follow view.
    _driver.position = Vector3(-0.42, 0.78, -0.12)
    _driver.rotation = Vector3.ZERO
    _driver.visible = true
    _driver.set_physics_process(false)
    _driver.set("velocity", Vector3.ZERO)
    if _driver.has_method("set_interaction_prompt"):
        _driver.call("set_interaction_prompt",
            GameSettings.localized("EXIT VEHICLE", "پیاده شدن از خودرو"),
            Callable(self, "_exit_vehicle"))
    _speed = 0.0

func _exit_vehicle(body: Node3D) -> void:
    if _driver == null or body != _driver or not is_instance_valid(_driver):
        return
    var exit_position := global_position + global_transform.basis.x * 2.5 + Vector3.UP * 0.2
    var restore_parent := _driver_original_parent
    if not is_instance_valid(restore_parent):
        restore_parent = get_tree().current_scene
    _driver.reparent(restore_parent)
    _driver.global_position = exit_position
    _driver.global_rotation = global_rotation
    _driver.visible = true
    if is_instance_valid(_driver_collision):
        _driver_collision.set_deferred("disabled", false)
    _driver.set_physics_process(true)
    _driver.set("velocity", Vector3.ZERO)
    _driver_collision = null
    if _driver.has_method("clear_interaction_prompt"):
        _driver.call("clear_interaction_prompt", Callable(self, "_exit_vehicle"))
    _driver = null
    _driver_original_parent = null
    _speed = 0.0

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= 24.0 * delta
    else:
        velocity.y = 0.0
    if _driver == null:
        velocity.x = move_toward(velocity.x, 0.0, braking * delta)
        velocity.z = move_toward(velocity.z, 0.0, braking * delta)
        move_and_slide()
        return

    # The player's physics loop is paused while seated, so the vehicle must
    # consume the mobile Z/interact action itself or the exit prompt is inert.
    var controls := get_tree().get_first_node_in_group("mobile_controls")
    if is_instance_valid(controls) and controls.has_method("consume_interact") and controls.call("consume_interact"):
        _exit_vehicle(_driver)
        return
    if _exit_key_requested:
        _exit_key_requested = false
        _exit_vehicle(_driver)
        return

    var input_vector := Vector2.ZERO
    if is_instance_valid(controls) and controls.has_method("get_move_vector"):
        input_vector = controls.call("get_move_vector")
    var keyboard_forward := float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))
    var keyboard_steer := float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
    if absf(input_vector.x) < 0.08 and absf(input_vector.y) < 0.08:
        input_vector = Vector2(keyboard_steer, -keyboard_forward)

    var throttle := clampf(-input_vector.y, -1.0, 1.0)
    var steer := clampf(input_vector.x, -1.0, 1.0)
    var desired_speed := throttle * (max_forward_speed if throttle >= 0.0 else max_reverse_speed)
    var rate := acceleration if absf(throttle) > 0.05 else braking
    _speed = move_toward(_speed, desired_speed, rate * delta)
    if absf(_speed) > 0.35:
        rotate_y(-steer * steering_rate * delta * clampf(absf(_speed) / max_forward_speed, 0.25, 1.0) * signf(_speed))
    var forward := -global_transform.basis.z.normalized()
    velocity.x = forward.x * _speed
    velocity.z = forward.z * _speed
    move_and_slide()

    _wheel_spin += _speed * delta / 0.34
    _steering_angle = lerpf(_steering_angle, steer * 0.32, clampf(delta * 6.0, 0.0, 1.0))
    for wheel in _wheel_nodes:
        if not is_instance_valid(wheel):
            continue
        wheel.rotate_x(_speed * delta / 0.34)
        var wheel_name := wheel.name.to_lower()
        if wheel_name.contains("front") or wheel_name.ends_with("_fl") or wheel_name.ends_with("_fr"):
            wheel.rotation.y = _steering_angle
