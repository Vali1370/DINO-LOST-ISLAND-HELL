extends CharacterBody3D

signal health_changed(current_health: float, maximum_health: float)
signal ammo_changed(magazine: int, reserve: int)
signal weapon_changed(weapon_name: String, weapon_index: int)
signal aim_target_changed(targeted: bool)
signal died

@export var walk_speed: float = 5.2
@export var run_speed: float = 8.6
@export var mouse_sensitivity: float = 0.002
@export var touch_sensitivity: float = 0.003
@export var jump_velocity: float = 4.8
@export var jump_buffer_duration: float = 0.22
@export var max_health: float = 200.0
@export var health_regen_delay: float = 3.5
@export var health_regen_per_second: float = 7.5
var _health_regen_timer: float = 0.0
const WEAPON_ORDER := ["rifle", "shotgun", "smg", "bazooka"]
const WEAPON_DATA := {
    "rifle": {"label_en":"ASSAULT RIFLE", "label_fa":"تفنگ تهاجمی", "damage":38.0, "range":85.0, "magazine":30, "reserve":180, "reload":1.45, "interval":0.115, "pellets":1, "spread":0.0, "explosion":0.0},
    "shotgun": {"label_en":"SHOTGUN", "label_fa":"شاتگان", "damage":13.0, "range":30.0, "magazine":8, "reserve":48, "reload":1.75, "interval":0.78, "pellets":9, "spread":0.105, "explosion":0.0},
    "smg": {"label_en":"SUBMACHINE GUN", "label_fa":"مسلسل", "damage":23.0, "range":58.0, "magazine":45, "reserve":270, "reload":1.35, "interval":0.075, "pellets":1, "spread":0.018, "explosion":0.0},
    "bazooka": {"label_en":"ROCKET LAUNCHER", "label_fa":"بازوکا", "damage":185.0, "range":100.0, "magazine":1, "reserve":6, "reload":2.5, "interval":1.15, "pellets":1, "spread":0.0, "explosion":7.5}
}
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
var current_weapon_index: int = 0
var weapon_ammo: Dictionary = {}
var fire_timer: float = 0.0
var reload_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var keyboard_jump_requested: bool = false
var auto_aim_timer: float = 0.0
var aim_locked: bool = false
var is_reloading: bool = false
var weapon_hand_socket: Node3D
var _weapon_sound_cache: Dictionary = {}
var _camera_occluded_meshes: Array[GeometryInstance3D] = []
var _camera_occlusion_timer: float = 0.0
var interaction_label: String = ""
var interaction_action: Callable = Callable()
var _ladder_traversing: bool = false
var _ladder_start: Vector3 = Vector3.ZERO
var _ladder_end: Vector3 = Vector3.ZERO
var _ladder_elapsed: float = 0.0
var _ladder_duration: float = 2.2
var _ladder_completed: Callable = Callable()

func _ready() -> void:
    add_to_group("player")
    if is_instance_valid(GameSettings):
        camera.fov = GameSettings.camera_fov
    health = max_health
    for weapon_id in WEAPON_ORDER:
        var data: Dictionary = WEAPON_DATA[weapon_id]
        weapon_ammo[weapon_id] = {"magazine": int(data.magazine), "reserve": int(data.reserve)}
    _sync_current_weapon_ammo()
    _build_weapon_visual()
    _attach_weapon_to_character_hand()
    muzzle_flash.visible = false
    health_changed.emit(health, max_health)
    ammo_changed.emit(magazine_ammo, reserve_ammo)
    weapon_changed.emit(current_weapon_id(), current_weapon_index)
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
        elif event.keycode == KEY_1:
            select_weapon(0)
        elif event.keycode == KEY_2:
            select_weapon(1)
        elif event.keycode == KEY_3:
            select_weapon(2)
        elif event.keycode == KEY_4:
            select_weapon(3)
        elif event.keycode == KEY_Q:
            cycle_weapon()
        elif event.keycode == KEY_E:
            _try_interact()

func _physics_process(delta: float) -> void:
    if _ladder_traversing:
        _update_ladder_traversal(delta)
        return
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
        # The right-hand C-stick supplies camera look while the left stick moves.
        if mobile_controls.has_method("get_look_vector"):
            var mobile_look: Vector2 = mobile_controls.get_look_vector()
            if mobile_look.length() > 0.05:
                _rotate_look(mobile_look * 7.0, touch_sensitivity)
        if mobile_controls.consume_jump():
            jump_pressed = true
        if mobile_controls.consume_fire():
            shoot()
        if mobile_controls.consume_reload():
            start_reload()
        if mobile_controls.consume_weapon_switch():
            cycle_weapon()
        if mobile_controls.has_method("consume_interact") and mobile_controls.consume_interact():
            _try_interact()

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

func current_weapon_id() -> String:
    return WEAPON_ORDER[clampi(current_weapon_index, 0, WEAPON_ORDER.size() - 1)]

func _current_weapon_data() -> Dictionary:
    return WEAPON_DATA[current_weapon_id()]

func _sync_current_weapon_ammo() -> void:
    var ammo: Dictionary = weapon_ammo.get(current_weapon_id(), {"magazine": 0, "reserve": 0})
    magazine_ammo = int(ammo.magazine)
    reserve_ammo = int(ammo.reserve)

func _save_current_weapon_ammo() -> void:
    weapon_ammo[current_weapon_id()] = {"magazine": magazine_ammo, "reserve": reserve_ammo}

func select_weapon(index: int) -> void:
    if index < 0 or index >= WEAPON_ORDER.size() or index == current_weapon_index or is_reloading:
        return
    _save_current_weapon_ammo()
    current_weapon_index = index
    _sync_current_weapon_ammo()
    fire_timer = 0.0
    _build_weapon_visual()
    _attach_weapon_to_character_hand()
    ammo_changed.emit(magazine_ammo, reserve_ammo)
    weapon_changed.emit(current_weapon_id(), current_weapon_index)

func cycle_weapon() -> void:
    select_weapon((current_weapon_index + 1) % WEAPON_ORDER.size())

func _build_weapon_visual() -> void:
    if not is_instance_valid(weapon):
        return
    if _attach_imported_weapon_model():
        return
    for child in weapon.get_children():
        if child != muzzle_flash:
            child.queue_free()
    var weapon_id := current_weapon_id()
    var metal := _weapon_material(Color(0.10, 0.13, 0.14), 0.82)
    var dark := _weapon_material(Color(0.035, 0.045, 0.04), 0.22)
    var accent := _weapon_material(Color(0.32, 0.29, 0.20), 0.62)
    if weapon_id == "bazooka":
        _add_weapon_box("RocketTube", Vector3(0.0, 0.02, -0.24), Vector3(0.25, 0.25, 0.92), metal)
        _add_weapon_box("RearGrip", Vector3(0.0, -0.19, 0.12), Vector3(0.13, 0.25, 0.16), dark)
        _add_weapon_box("Sight", Vector3(0.0, 0.18, -0.18), Vector3(0.08, 0.08, 0.25), accent)
        _add_weapon_cylinder("RocketMuzzle", Vector3(0.0, 0.02, -0.73), 0.16, 0.055, metal)
        weapon.position = Vector3(0.30, -0.22, -0.52)
    elif weapon_id == "shotgun":
        _add_weapon_box("ShotgunReceiver", Vector3(0.0, -0.01, -0.18), Vector3(0.16, 0.16, 0.42), metal)
        _add_weapon_box("ShotgunStock", Vector3(0.0, -0.02, 0.16), Vector3(0.13, 0.15, 0.36), dark)
        _add_weapon_box("ShotgunPump", Vector3(0.0, -0.07, -0.43), Vector3(0.19, 0.12, 0.30), accent)
        _add_weapon_cylinder("ShotgunBarrelA", Vector3(-0.045, 0.035, -0.66), 0.035, 0.48, metal)
        _add_weapon_cylinder("ShotgunBarrelB", Vector3(0.045, 0.035, -0.66), 0.035, 0.48, metal)
        weapon.position = Vector3(0.28, -0.25, -0.56)
    elif weapon_id == "smg":
        _add_weapon_box("SMGReceiver", Vector3(0.0, 0.0, -0.16), Vector3(0.15, 0.16, 0.38), metal)
        _add_weapon_box("SMGGrip", Vector3(0.0, -0.15, 0.03), Vector3(0.10, 0.22, 0.13), dark)
        _add_weapon_box("SMGMagazine", Vector3(0.0, -0.19, -0.13), Vector3(0.09, 0.26, 0.12), accent)
        _add_weapon_cylinder("SMGBarrel", Vector3(0.0, 0.035, -0.48), 0.035, 0.34, metal)
        weapon.position = Vector3(0.28, -0.25, -0.56)
    else:
        _add_weapon_box("RifleReceiver", Vector3(0.0, 0.0, -0.16), Vector3(0.15, 0.16, 0.38), metal)
        _add_weapon_box("RifleStock", Vector3(0.0, -0.01, 0.18), Vector3(0.13, 0.14, 0.34), dark)
        _add_weapon_box("RifleHandguard", Vector3(0.0, 0.02, -0.43), Vector3(0.17, 0.12, 0.36), metal)
        _add_weapon_box("RifleMagazine", Vector3(0.0, -0.18, -0.10), Vector3(0.10, 0.27, 0.13), dark)
        _add_weapon_cylinder("Barrel", Vector3(0.0, 0.04, -0.69), 0.03, 0.42, accent)
        _add_weapon_box("RifleOptic", Vector3(0.0, 0.14, -0.20), Vector3(0.08, 0.08, 0.20), dark)
        _add_weapon_box("RifleTopRail", Vector3(0.0, 0.105, -0.34), Vector3(0.045, 0.035, 0.46), accent)
        _add_weapon_box("RifleForegrip", Vector3(0.0, -0.10, -0.48), Vector3(0.08, 0.16, 0.10), dark)
        weapon.position = Vector3(0.28, -0.25, -0.58)
    if is_instance_valid(muzzle_flash):
        muzzle_flash.position = Vector3(0.0, 0.035, -0.94 if weapon_id == "bazooka" else -0.90)
        muzzle_flash.visible = false



func _attach_weapon_to_character_hand() -> void:
    if not is_instance_valid(weapon):
        return
    var visual := get_node_or_null("CharacterVisual")
    if visual == null or not visual.has_method("create_right_hand_weapon_socket"):
        return
    if not is_instance_valid(weapon_hand_socket):
        weapon_hand_socket = visual.create_right_hand_weapon_socket()
    if not is_instance_valid(weapon_hand_socket):
        return
    if weapon.get_parent() != weapon_hand_socket:
        weapon.reparent(weapon_hand_socket, false)
    # Local grip offset: the weapon's muzzle points forward from the scout's right hand.
    weapon.position = Vector3(0.045, -0.015, -0.035)
    weapon.rotation_degrees = Vector3(0.0, 0.0, 0.0)
    var imported_holder := weapon.get_node_or_null("WeaponModel") as Node3D
    if is_instance_valid(imported_holder):
        imported_holder.position = Vector3.ZERO

func _attach_imported_weapon_model() -> bool:
    var model_paths := {
        "rifle": "res://assets/weapons/assault_rifle.glb",
        "shotgun": "res://assets/weapons/shotgun.glb",
        "smg": "res://assets/weapons/smg.glb",
        "bazooka": "res://assets/weapons/bazooka.glb"
    }
    var model_path := String(model_paths.get(current_weapon_id(), ""))
    if model_path.is_empty() or not ResourceLoader.exists(model_path):
        return false
    var packed := load(model_path) as PackedScene
    if packed == null:
        push_warning("Weapon GLB could not be loaded: " + model_path)
        return false
    for child in weapon.get_children():
        if child != muzzle_flash:
            child.queue_free()
    var holder := Node3D.new()
    holder.name = "WeaponModel"
    weapon.add_child(holder)
    var model_root := packed.instantiate() as Node3D
    if model_root == null:
        holder.queue_free()
        return false
    holder.add_child(model_root)
    var meshes := model_root.find_children("*", "MeshInstance3D", true, false)
    if model_root is MeshInstance3D:
        meshes.push_front(model_root)
    var bounds := AABB()
    var has_bounds := false
    for node in meshes:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var relative := model_root.global_transform.affine_inverse() * mesh_instance.global_transform
        var mesh_bounds: AABB = relative * mesh_instance.get_aabb()
        bounds = mesh_bounds if not has_bounds else bounds.merge(mesh_bounds)
        has_bounds = true
    if not has_bounds or bounds.size.length() < 0.05:
        holder.queue_free()
        push_warning("Weapon GLB has no usable mesh bounds: " + model_path)
        return false
    var dimensions := bounds.size
    var longest_axis := 0
    if dimensions.y > dimensions.x and dimensions.y >= dimensions.z:
        longest_axis = 1
    elif dimensions.z > dimensions.x and dimensions.z > dimensions.y:
        longest_axis = 2
    var forward := Vector3(0.0, 0.0, -1.0)
    var source_axis := Vector3.RIGHT if longest_axis == 0 else (Vector3.UP if longest_axis == 1 else Vector3.BACK)
    model_root.quaternion = Quaternion(source_axis, forward)
    var target_length := 1.02 if current_weapon_id() == "bazooka" else 0.82
    var source_length := maxf(dimensions.x, maxf(dimensions.y, dimensions.z))
    var uniform_scale := target_length / maxf(source_length, 0.001)
    model_root.scale = model_root.scale * uniform_scale
    var rotated_center := model_root.quaternion * bounds.get_center() * uniform_scale
    model_root.position = -rotated_center
    holder.position = Vector3(0.28, -0.25, -0.56)
    if current_weapon_id() == "bazooka":
        holder.position = Vector3(0.30, -0.22, -0.52)
    if is_instance_valid(muzzle_flash):
        muzzle_flash.position = Vector3(0.0, 0.035, -0.94 if current_weapon_id() == "bazooka" else -0.90)
        muzzle_flash.visible = false
    print("WEAPON MODEL ATTACHED: %s | meshes=%d | scale=%.3f" % [model_path, meshes.size(), uniform_scale])
    return true

func _weapon_material(color: Color, metallic_value: float) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic_value
    material.roughness = 0.38
    return material

func _add_weapon_box(node_name: String, local_position: Vector3, dimensions: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = node_name
    var box := BoxMesh.new()
    box.size = dimensions
    mesh_instance.mesh = box
    mesh_instance.material_override = material
    mesh_instance.position = local_position
    weapon.add_child(mesh_instance)

func _add_weapon_cylinder(node_name: String, local_position: Vector3, radius: float, length: float, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = node_name
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = radius
    cylinder.bottom_radius = radius
    cylinder.height = length
    mesh_instance.mesh = cylinder
    mesh_instance.material_override = material
    mesh_instance.rotation_degrees.x = 90.0
    mesh_instance.position = local_position
    weapon.add_child(mesh_instance)

func _center_ray_hit(direction_override: Vector3 = Vector3.ZERO, range_override: float = -1.0) -> Dictionary:
    var ray_start := camera.global_position
    var ray_direction := direction_override.normalized() if direction_override.length_squared() > 0.0001 else -camera.global_transform.basis.z
    var ray_range := range_override if range_override > 0.0 else float(_current_weapon_data().range)
    var ray_end := ray_start + ray_direction * ray_range
    var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
    query.exclude = [get_rid()]
    # Layer 1 is world geometry; layer 2 includes flying-dinosaur hit bodies.
    query.collision_mask = 3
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
    var data := _current_weapon_data()
    magazine_ammo -= 1
    fire_timer = float(data.interval)
    _save_current_weapon_ammo()
    ammo_changed.emit(magazine_ammo, reserve_ammo)
    _play_weapon_feedback()
    if current_weapon_id() == "bazooka":
        _fire_rocket(data)
    else:
        for pellet_index in range(int(data.pellets)):
            var spread := float(data.spread)
            var direction := -camera.global_transform.basis.z
            if spread > 0.0:
                direction = (direction + camera.global_transform.basis.x * randf_range(-spread, spread) + camera.global_transform.basis.y * randf_range(-spread, spread)).normalized()
            var hit := _center_ray_hit(direction, float(data.range))
            if not hit.is_empty():
                _damage_hit_target(hit, float(data.damage))

func _damage_hit_target(hit: Dictionary, damage: float) -> void:
    var collider := hit.get("collider") as Node
    while is_instance_valid(collider):
        if collider.is_in_group("dinosaurs"):
            if collider.has_method("take_damage"):
                collider.take_damage(damage)
            return
        collider = collider.get_parent()

func _fire_rocket(data: Dictionary) -> void:
    var hit := _center_ray_hit(-camera.global_transform.basis.z, float(data.range))
    var impact_point: Vector3 = hit.get("position", camera.global_position + (-camera.global_transform.basis.z * float(data.range)))
    var explosion_radius := float(data.explosion)
    var sphere := SphereShape3D.new()
    sphere.radius = explosion_radius
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, impact_point)
    query.collide_with_areas = false
    query.collide_with_bodies = true
    query.exclude = [get_rid()]
    var hits := get_world_3d().direct_space_state.intersect_shape(query, 48)
    var damaged: Array[Node] = []
    for blast_hit in hits:
        var collider := blast_hit.get("collider") as Node
        while is_instance_valid(collider):
            if collider.is_in_group("dinosaurs"):
                if not damaged.has(collider):
                    damaged.append(collider)
                    var distance: float = collider.global_position.distance_to(impact_point)
                    var falloff := clampf(1.0 - distance / explosion_radius, 0.25, 1.0)
                    if collider.has_method("take_damage"):
                        collider.take_damage(float(data.damage) * falloff)
                break
            collider = collider.get_parent()
    _spawn_rocket_blast(impact_point, explosion_radius)

func _spawn_rocket_blast(position_world: Vector3, radius: float) -> void:
    var blast := MeshInstance3D.new()
    blast.name = "RocketBlastEffect"
    var sphere_mesh := SphereMesh.new()
    sphere_mesh.radius = 0.35
    sphere_mesh.height = 0.7
    blast.mesh = sphere_mesh
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color(1.0, 0.42, 0.08, 0.82)
    material.emission_enabled = true
    material.emission = Color(1.0, 0.18, 0.025)
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    blast.material_override = material
    get_tree().current_scene.add_child(blast)
    blast.global_position = position_world
    var tween := create_tween()
    tween.tween_property(blast, "scale", Vector3.ONE * (radius / 0.35), 0.22)
    tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.25)
    tween.tween_callback(blast.queue_free)

func _play_weapon_feedback() -> void:
    _play_weapon_shot_sound()
    muzzle_flash.visible = true
    var flash_light := muzzle_flash.get_node_or_null("FlashLight") as OmniLight3D
    if is_instance_valid(flash_light):
        flash_light.light_energy = 2.8
        var light_tween := create_tween()
        light_tween.tween_property(flash_light, "light_energy", 0.0, 0.075)
    var recoil_tween := create_tween()
    var kick := 0.10 if current_weapon_id() == "bazooka" else (0.075 if current_weapon_id() == "shotgun" else 0.035)
    var original_z := weapon.position.z
    recoil_tween.tween_property(weapon, "position:z", original_z + kick, 0.055)
    recoil_tween.tween_property(weapon, "position:z", original_z, 0.12)
    get_tree().create_timer(0.09).timeout.connect(func():
        if is_instance_valid(muzzle_flash):
            muzzle_flash.visible = false
    )


func _play_weapon_shot_sound() -> void:
    var weapon_id := current_weapon_id()
    var stream := _weapon_sound_cache.get(weapon_id) as AudioStreamWAV
    if stream == null:
        stream = _build_weapon_shot_stream(weapon_id)
        _weapon_sound_cache[weapon_id] = stream
    var player := AudioStreamPlayer3D.new()
    player.name = "WeaponShot_" + weapon_id
    player.stream = stream
    player.unit_size = 8.0
    player.max_distance = 85.0
    player.volume_db = -3.0 if weapon_id == "bazooka" else -5.0
    var parent: Node = get_tree().current_scene
    if not is_instance_valid(parent):
        parent = get_tree().root
    parent.add_child(player)
    player.global_position = muzzle_flash.global_position if is_instance_valid(muzzle_flash) else camera.global_position
    player.finished.connect(player.queue_free)
    player.play()


func _build_weapon_shot_stream(weapon_id: String) -> AudioStreamWAV:
    var sample_rate := 22050
    var duration := 0.24
    var body_frequency := 92.0
    var crack_level := 0.62
    var thump_level := 0.25
    match weapon_id:
        "shotgun":
            duration = 0.34
            body_frequency = 58.0
            crack_level = 0.88
            thump_level = 0.48
        "smg":
            duration = 0.19
            body_frequency = 118.0
            crack_level = 0.52
            thump_level = 0.18
        "bazooka":
            duration = 0.58
            body_frequency = 42.0
            crack_level = 0.42
            thump_level = 0.78
    var count := int(sample_rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    var phase := 0.0
    var phase_low := 0.0
    for i in range(count):
        var t := float(i) / float(sample_rate)
        var progress := t / duration
        var envelope := exp(-progress * (11.0 if weapon_id != "bazooka" else 6.0))
        phase += TAU * body_frequency * (1.0 - progress * 0.22) / float(sample_rate)
        phase_low += TAU * (body_frequency * 0.48) / float(sample_rate)
        var crack_envelope := exp(-t * 95.0)
        var noise := randf_range(-1.0, 1.0) * crack_envelope * crack_level
        var body := sin(phase) * envelope * 0.42
        var low_thump := sin(phase_low) * exp(-t * 19.0) * thump_level
        var mechanical_tail := sin(TAU * (body_frequency * 2.7) * t) * exp(-t * 28.0) * 0.10
        var sample := clampf(noise + body + low_thump + mechanical_tail, -0.95, 0.95)
        bytes.encode_s16(i * 2, int(sample * 32767.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = sample_rate
    wav.stereo = false
    wav.data = bytes
    return wav

func start_reload() -> void:
    if is_reloading or magazine_ammo >= int(_current_weapon_data().magazine) or reserve_ammo <= 0:
        return
    is_reloading = true
    reload_timer = float(_current_weapon_data().reload)

func _finish_reload() -> void:
    var needed := int(_current_weapon_data().magazine) - magazine_ammo
    var loaded := mini(needed, reserve_ammo)
    magazine_ammo += loaded
    reserve_ammo -= loaded
    is_reloading = false
    _save_current_weapon_ammo()
    ammo_changed.emit(magazine_ammo, reserve_ammo)

func _find_mobile_controls() -> void:
    var controls := get_tree().get_first_node_in_group("mobile_controls")
    if controls:
        mobile_controls = controls as Control
        if mobile_controls.has_method("set_interaction_available"):
            mobile_controls.call("set_interaction_available", interaction_action.is_valid(), interaction_label)

func set_interaction_prompt(label: String, action: Callable) -> void:
    interaction_label = label
    interaction_action = action
    if is_instance_valid(mobile_controls) and mobile_controls.has_method("set_interaction_available"):
        mobile_controls.call("set_interaction_available", true, label)

func clear_interaction_prompt(action: Callable = Callable()) -> void:
    if action.is_valid() and interaction_action != action:
        return
    interaction_label = ""
    interaction_action = Callable()
    if is_instance_valid(mobile_controls) and mobile_controls.has_method("set_interaction_available"):
        mobile_controls.call("set_interaction_available", false, "")

func _try_interact() -> void:
    if interaction_action.is_valid():
        interaction_action.call(self)

func begin_ladder_traversal(start_position: Vector3, destination: Vector3, duration: float = 2.2, completed: Callable = Callable()) -> void:
    if _ladder_traversing:
        return
    _ladder_traversing = true
    # Ladder traversal must remain active even if another gameplay state temporarily disabled physics.
    set_physics_process(true)
    global_position = start_position
    _ladder_start = start_position
    _ladder_end = destination
    _ladder_elapsed = 0.0
    _ladder_duration = maxf(duration, 0.5)
    _ladder_completed = completed
    velocity = Vector3.ZERO
    interaction_action = Callable()
    interaction_label = ""
    if is_instance_valid(mobile_controls) and mobile_controls.has_method("set_interaction_available"):
        mobile_controls.call("set_interaction_available", false, "")

func _update_ladder_traversal(delta: float) -> void:
    _ladder_elapsed += delta
    var t := clampf(_ladder_elapsed / _ladder_duration, 0.0, 1.0)
    var smooth_t := t * t * (3.0 - 2.0 * t)
    global_position = _ladder_start.lerp(_ladder_end, smooth_t)
    velocity = Vector3.ZERO
    if t >= 1.0:
        _ladder_traversing = false
        global_position = _ladder_end
        if _ladder_completed.is_valid():
            _ladder_completed.call()
        _ladder_completed = Callable()

func _process(delta: float) -> void:
    if health > 0.0 and health < max_health:
        if _health_regen_timer > 0.0:
            _health_regen_timer = maxf(_health_regen_timer - delta, 0.0)
        else:
            health = minf(health + health_regen_per_second * delta, max_health)
            health_changed.emit(health, max_health)
    _camera_occlusion_timer -= delta
    if _camera_occlusion_timer <= 0.0:
        _camera_occlusion_timer = 0.05
        _update_camera_occlusion()

func _update_camera_occlusion() -> void:
    for previous_mesh in _camera_occluded_meshes:
        if is_instance_valid(previous_mesh):
            previous_mesh.visible = true
    _camera_occluded_meshes.clear()
    if not is_instance_valid(camera) or not is_inside_tree():
        return
    var ray_start := camera.global_position
    var ray_end := global_position + Vector3.UP * 1.05
    var exclude: Array[RID] = [get_rid()]
    var space := get_world_3d().direct_space_state
    for _pass in range(16):
        var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
        query.collision_mask = 1
        query.hit_from_inside = true
        query.hit_back_faces = true
        query.collide_with_areas = false
        query.collide_with_bodies = true
        query.exclude = exclude
        var hit := space.intersect_ray(query)
        if hit.is_empty():
            break
        # A companion, dinosaur or vehicle may cross the camera ray before
        # the actual building wall. Exclude it and keep searching instead of
        # aborting the visibility pass at the first non-static collider.
        var blocker := hit.get("collider") as CollisionObject3D
        if not is_instance_valid(blocker):
            break
        exclude.append(blocker.get_rid())
        if not blocker.name.ends_with("Collider"):
            continue
        var visual_name := blocker.name.trim_suffix("Collider")
        var visual := blocker.get_parent().get_node_or_null(visual_name) as GeometryInstance3D if blocker.get_parent() != null else null
        if visual == null:
            continue
        var lower_name := visual.name.to_lower()
        var is_interior_occluder := lower_name.contains("wall") or lower_name.contains("roof") or lower_name.contains("door") or lower_name.contains("window") or lower_name.contains("lintel") or lower_name.contains("divider") or lower_name.contains("partition")
        if is_interior_occluder and visual.visible:
            visual.visible = false
            _camera_occluded_meshes.append(visual)

func take_damage(amount: float) -> void:
    if health <= 0.0 or amount <= 0.0:
        return
    health = clampf(health - amount, 0.0, max_health)
    _health_regen_timer = health_regen_delay
    health_changed.emit(health, max_health)
    if health <= 0.0:
        set_physics_process(false)
        set_process_input(false)
        set_process_unhandled_input(false)
        died.emit()

func heal(amount: float) -> void:
    health = clampf(health + amount, 0.0, max_health)
    health_changed.emit(health, max_health)

func _rotate_look(relative_motion: Vector2, sensitivity: float) -> void:
    rotate_y(-relative_motion.x * sensitivity)
    head.rotate_x(-relative_motion.y * sensitivity)
    head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))
