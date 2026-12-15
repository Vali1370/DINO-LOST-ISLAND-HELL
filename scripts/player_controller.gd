extends CharacterBody3D

signal health_changed(current_health: float, maximum_health: float)
signal ammo_changed(magazine: int, reserve: int)
signal aim_target_changed(targeted: bool)
signal died

@export var walk_speed: float = 5.2
@export var run_speed: float = 8.6
@export var mouse_sensitivity: float = 0.002
@export var touch_sensitivity: float = 0.003
@export var jump_velocity: float = 4.8
@export var jump_buffer_duration: float = 0.22
@export var max_health: float = 100.0
@export var weapon_damage: float = 50.0
@export var weapon_range: float = 65.0
@export var magazine_size: int = 12
@export var starting_reserve_ammo: int = 120
@export var reload_duration: float = 1.0
@export var fire_interval: float = 0.20
@export var auto_aim_check_interval: float = 0.06

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var weapon: Node3D = $Head/Camera3D/Weapon
@onready var muzzle_flash: Node3D = $Head/Camera3D/Weapon/MuzzleFlash

var health: float
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var mobile_controls: Control
var magazine_ammo: int
var reserve_ammo: int
var fire_timer: float = 0.0
var reload_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var keyboard_jump_requested: bool = false
var auto_aim_timer: float = 0.0
var aim_locked: bool = false
var is_reloading: bool = false

func _ready() -> void:
    add_to_group("player")
    health = max_health
    magazine_ammo = magazine_size
    reserve_ammo = starting_reserve_ammo
    muzzle_flash.visible = false
    health_changed.emit(health, max_health)
    ammo_changed.emit(magazine_ammo, reserve_ammo)
    call_deferred("_find_mobile_controls")
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _rotate_look(event.relative, mouse_sensitivity)
    elif event is InputEventScreenDrag:
        if event.position.x >= get_viewport().get_visible_rect().size.x * 0.45:
            _rotate_look(event.relative, touch_sensitivity)
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
                shoot()
            else:
                Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif event is InputEventKey and event.pressed:
        if event.keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif event.keycode == KEY_SPACE:
            keyboard_jump_requested = true
        elif event.keycode == KEY_F:
            shoot()
        elif event.keycode == KEY_R:
            start_reload()

func _physics_process(delta: float) -> void:
    fire_timer = maxf(fire_timer - delta, 0.0)
    auto_aim_timer = maxf(auto_aim_timer - delta, 0.0)
    if is_reloading:
        reload_timer -= delta
        if reload_timer <= 0.0:
            _finish_reload()

    if not is_instance_valid(mobile_controls):
        _find_mobile_controls()
    if not is_on_floor():
        velocity.y -= gravity * delta

    var jump_pressed: bool = keyboard_jump_requested
    keyboard_jump_requested = false
    var mobile_move := Vector2.ZERO
    var mobile_run := false
    if is_instance_valid(mobile_controls):
        mobile_move = mobile_controls.get_move_vector()
        mobile_run = mobile_controls.is_running()
        if mobile_controls.consume_jump():
            jump_pressed = true
        if mobile_controls.consume_fire():
            shoot()
        if mobile_controls.consume_reload():
            start_reload()

    if jump_pressed:
        jump_buffer_timer = jump_buffer_duration
    else:
        jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
    if jump_buffer_timer > 0.0 and is_on_floor():
        velocity.y = jump_velocity
        jump_buffer_timer = 0.0

    var keyboard_input := Vector2(
        float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
        float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
    )
    var input_2d := mobile_move if mobile_move.length() > 0.05 else keyboard_input
    input_2d = input_2d.limit_length(1.0)
    var direction := (global_transform.basis * Vector3(input_2d.x, 0.0, input_2d.y)).normalized()
    var speed := run_speed if (Input.is_key_pressed(KEY_SHIFT) or mobile_run) else walk_speed
    if direction.length() > 0.01:
        velocity.x = direction.x * speed
        velocity.z = direction.z * speed
    else:
        velocity.x = move_toward(velocity.x, 0.0, walk_speed)
        velocity.z = move_toward(velocity.z, 0.0, walk_speed)
    move_and_slide()

    # Fire automatically only when a dinosaur is directly under the center reticle.
    if auto_aim_timer <= 0.0:
        auto_aim_timer = auto_aim_check_interval
        var aimed_dinosaur := _get_aimed_dinosaur()
        var has_target := is_instance_valid(aimed_dinosaur)
        if has_target != aim_locked:
            aim_locked = has_target
            aim_target_changed.emit(aim_locked)
        if has_target:
            if magazine_ammo <= 0 and reserve_ammo > 0 and not is_reloading:
                start_reload()
            elif not is_reloading and fire_timer <= 0.0:
                shoot()

func _center_ray_hit() -> Dictionary:
    var ray_start := camera.global_position
    var ray_end := ray_start + (-camera.global_transform.basis.z * weapon_range)
    var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
    query.exclude = [get_rid()]
    query.collide_with_areas = false
    query.collide_with_bodies = true
    return get_world_3d().direct_space_state.intersect_ray(query)

func _get_aimed_dinosaur() -> Node:
    var hit := _center_ray_hit()
    if hit.is_empty():
        return null
    var collider := hit.get("collider") as Node
    while is_instance_valid(collider):
        if collider.is_in_group("dinosaurs"):
            return collider
        collider = collider.get_parent()
    return null

func shoot() -> void:
    if is_reloading or fire_timer > 0.0:
        return
    if magazine_ammo <= 0:
        if reserve_ammo > 0:
            start_reload()
        return
    magazine_ammo -= 1
    fire_timer = fire_interval
    ammo_changed.emit(magazine_ammo, reserve_ammo)
    _play_weapon_feedback()
    var hit := _center_ray_hit()
    if not hit.is_empty():
        var collider := hit.get("collider") as Node
        while is_instance_valid(collider):
            if collider.is_in_group("dinosaurs"):
                if collider.has_method("take_damage"):
                    collider.take_damage(weapon_damage)
                break
            collider = collider.get_parent()

func _play_weapon_feedback() -> void:
    muzzle_flash.visible = true
    var flash_light := muzzle_flash.get_node_or_null("FlashLight") as OmniLight3D
    if is_instance_valid(flash_light):
        flash_light.light_energy = 2.8
        var light_tween := create_tween()
        light_tween.tween_property(flash_light, "light_energy", 0.0, 0.075)
    var recoil_tween := create_tween()
    recoil_tween.tween_property(weapon, "position:z", -0.46, 0.045)
    recoil_tween.tween_property(weapon, "position:z", -0.58, 0.09)
    get_tree().create_timer(0.09).timeout.connect(func():
        if is_instance_valid(muzzle_flash):
            muzzle_flash.visible = false
    )

func start_reload() -> void:
    if is_reloading or magazine_ammo >= magazine_size or reserve_ammo <= 0:
        return
    is_reloading = true
    reload_timer = reload_duration

func _finish_reload() -> void:
    var needed := magazine_size - magazine_ammo
    var loaded := mini(needed, reserve_ammo)
    magazine_ammo += loaded
    reserve_ammo -= loaded
    is_reloading = false
    ammo_changed.emit(magazine_ammo, reserve_ammo)

func _find_mobile_controls() -> void:
    var controls := get_tree().get_first_node_in_group("mobile_controls")
    if controls:
        mobile_controls = controls as Control

func take_damage(amount: float) -> void:
    health = clampf(health - amount, 0.0, max_health)
    health_changed.emit(health, max_health)
    if health <= 0.0:
        set_physics_process(false)
        died.emit()

func heal(amount: float) -> void:
    health = clampf(health + amount, 0.0, max_health)
    health_changed.emit(health, max_health)

func _rotate_look(relative_motion: Vector2, sensitivity: float) -> void:
    rotate_y(-relative_motion.x * sensitivity)
    head.rotate_x(-relative_motion.y * sensitivity)
    head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))
